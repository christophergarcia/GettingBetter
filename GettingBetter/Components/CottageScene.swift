import Metal
import RealityKit
import SwiftUI

struct Landscape: Equatable {
    var stage = 0
    var years = 0
    var season = (Calendar.current.component(.month, from: Date()) % 12) / 3
    var night = !(7...18).contains(Calendar.current.component(.hour, from: Date()))
    var drizzle = Calendar.current.component(.day, from: Date()).isMultiple(of: 4)
    var holiday = Holiday.ordinary
    var plots: [String] = []
    var ornaments: [String] = []
    var enrichment = 0

    func displayed(for holiday: Holiday, discreet: Bool) -> Self {
        var result = discreet ? Landscape(season: season, night: night, drizzle: drizzle) : self
        result.holiday = holiday
        // Christmas snow replaces the scheduled rain in both the scene and Relax audio.
        if holiday == .christmas { result.drizzle = false }
        return result
    }
}

// Only this small wrapper observes scroll state. Recomputing the whole garden
// on the first frame of a drag competes with the scroll view for the main thread.
@MainActor @Observable final class GardenViewport {
    var scrolling = false
}

struct GardenScene: View {
    let viewport: GardenViewport
    let scene: CottageScene
    @State private var visible = true

    var body: some View {
        var current = scene
        current.frozen = scene.frozen || viewport.scrolling || !visible
        return current.onScrollVisibilityChange(threshold: 0.01) { visible = $0 }
    }
}

struct CottageScene: UIViewRepresentable {
    var land: Landscape
    var water: Int = 0
    var quiet = false
    var hidden = false
    var frozen = false
    var picked: (String) -> Void = { _ in }
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.scenePhase) private var phase
    @Environment(\.appLocked) private var appLocked

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> DioramaHostView {
        DioramaHostView()
    }

    func updateUIView(_ view: DioramaHostView, context: Context) {
        let state = SharedDiorama.HostState(
            land: land,
            water: water,
            suspended: hidden || appLocked || phase == .background,
            frozen: frozen,
            motion: phase == .active && !reduce && !quiet,
            picked: picked
        )
        SharedDiorama.shared.registerOrUpdate(id: context.coordinator.id, container: view, state: state)
    }

    static func dismantleUIView(_ view: DioramaHostView, coordinator: Coordinator) {
        SharedDiorama.shared.unregister(id: coordinator.id)
    }

    final class Coordinator {
        let id = UUID()
    }
}

final class DioramaHostView: UIView {
    private var still: UIView?

    // Stopping the display link alone leaves RealityKit drawing the same frame.
    // Retain the last rendered frame during a scroll or presentation.
    func freeze(_ view: Diorama) {
        guard view.superview === self else { return }
        view.setMotion(false)
        guard let snapshot = view.snapshotView(afterScreenUpdates: false) else { return }
        snapshot.frame = bounds
        snapshot.isUserInteractionEnabled = false
        snapshot.isAccessibilityElement = false
        addSubview(snapshot)
        still = snapshot
        view.removeFromSuperview()
    }

    func clearStill() {
        still?.removeFromSuperview()
        still = nil
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        clipsToBounds = true
    }
    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 1, bounds.height > 1 else { return }
        for subview in subviews where subview.frame != bounds { subview.frame = bounds }
    }
}

@MainActor private final class SharedDiorama {
    static let shared = SharedDiorama()

    struct HostState {
        var land: Landscape
        var water: Int
        var suspended: Bool
        var frozen: Bool
        var motion: Bool
        var picked: (String) -> Void
    }

    private struct HostEntry {
        let id: UUID
        weak var container: DioramaHostView?
        var state: HostState
    }

    private var diorama: Diorama?
    private var hosts: [HostEntry] = []

    func registerOrUpdate(id: UUID, container: DioramaHostView, state: HostState) {
        hosts.removeAll { $0.container == nil }
        if let index = hosts.firstIndex(where: { $0.id == id }) {
            hosts[index].container = container
            hosts[index].state = state
            // Only the active (topmost) host drives the shared ARView.
            if index == hosts.count - 1 {
                apply(hosts[index])
            }
        } else {
            let entry = HostEntry(id: id, container: container, state: state)
            hosts.append(entry)
            apply(entry)
        }
    }

    func unregister(id: UUID) {
        hosts.removeAll { $0.id == id || $0.container == nil }
        if let active = hosts.last {
            apply(active)
        } else if let diorama {
            diorama.picked = { _ in }
            diorama.setMotion(false)
            diorama.removeFromSuperview()
        }
    }

    private func apply(_ entry: HostEntry) {
        guard let container = entry.container else { return }
        if entry.state.suspended {
            // A tab can disappear halfway down a long journal. Keep its last frame
            // for the return swipe unless the displayed landscape changed.
            if diorama?.land != entry.state.land { container.clearStill() }
            diorama?.setMotion(false)
            diorama?.removeFromSuperview()
            return
        }
        if entry.state.frozen {
            if let diorama { container.freeze(diorama) }
            return
        }
        container.clearStill()
        let view = diorama ?? {
            let created = Diorama(frame: container.bounds)
            diorama = created
            return created
        }()

        let reparented = view.superview !== container
        if reparented {
            view.removeFromSuperview()
            view.translatesAutoresizingMaskIntoConstraints = true
            view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            view.frame = container.bounds
            container.addSubview(view)
        } else if view.frame != container.bounds {
            view.frame = container.bounds
        }

        let state = entry.state
        view.picked = state.picked
        if view.land != state.land { view.build(state.land) }
        view.setMotion(state.motion)
        if !reparented, let last = view.water, last != state.water { view.shower() }
        view.water = state.water
    }
}

private typealias Point3 = SIMD3<Float>

/// A one-unit sphere or rounded box with only as many triangles as its size on screen needs.
/// RealityKit's generated shapes use 8,000 to 13,000 each, which adds up to millions for a full garden.
private final class Solid {
    private(set) var points: [(position: Point3, normal: Point3)] = []
    private(set) var indices: [UInt32] = []
    private var cachedMesh: MeshResource?

    private static let bead = Solid(rings: 7, segments: 10)
    private static let smallSphere = Solid(rings: 10, segments: 16)
    private static let sphere = Solid(rings: 20, segments: 32)
    private static let largeSphere = Solid(rings: 36, segments: 72)
    private static let box = Solid(bevel: 3)
    private static let largeBox = Solid(bevel: 6)

    static func fitting(_ size: Point3, box: Bool) -> Solid {
        let extent = size.max()
        if box { return extent < 0.9 ? Self.box : largeBox }
        return extent < 0.1 ? bead : extent < 0.3 ? smallSphere : extent < 1.3 ? sphere : largeSphere
    }

    private init(rings: Int, segments: Int) {
        for ring in 0...rings {
            let polar = Float(ring) / Float(rings) * .pi
            for segment in 0...segments {
                let turn = Float(segment) / Float(segments) * 2 * .pi
                let normal: Point3 = [sin(polar) * cos(turn), cos(polar), sin(polar) * sin(turn)]
                points.append((normal * 0.5, normal))
            }
        }
        addGrid(from: 0, columns: segments, rows: rings)
    }

    private init(bevel: Int) {
        let radius: Float = 0.13
        let flat = 0.5 - radius
        // Even steps around each rounded edge with a single flat span between them.
        let curve = (0...bevel).map { flat + radius * tan(Float($0) / Float(bevel) * .pi / 4) }
        let steps = curve.reversed().map { -$0 } + curve
        for axis in 0..<3 {
            for side: Float in [-1, 1] {
                let start = points.count
                for v in steps {
                    for u in steps {
                        var surface = Point3.zero
                        surface[axis] = side * 0.5
                        surface[(axis + 1) % 3] = u * side
                        surface[(axis + 2) % 3] = v
                        let core = simd_clamp(surface, .init(repeating: -flat), .init(repeating: flat))
                        let normal = simd_normalize(surface - core)
                        points.append((core + normal * radius, normal))
                    }
                }
                addGrid(from: start, columns: steps.count - 1, rows: steps.count - 1)
            }
        }
    }

    private func addGrid(from start: Int, columns: Int, rows: Int) {
        for row in 0..<rows {
            for column in 0..<columns {
                let a = UInt32(start + row * (columns + 1) + column)
                let b = a + 1
                let c = a + UInt32(columns + 1)
                let d = c + 1
                indices += [a, b, c, b, d, c]
            }
        }
    }

    /// The shape on its own, for parts that move independently.
    @MainActor var mesh: MeshResource {
        if let cachedMesh { return cachedMesh }
        let placed = Placement(solid: self, color: 0, position: .zero, size: .one, turn: .init(ix: 0, iy: 0, iz: 0, r: 1))
        let mesh = Placement.merge([placed], tint: { _ in 0 }) ?? .generateSphere(radius: 0.5)
        cachedMesh = mesh
        return mesh
    }
}

private struct Placement {
    let solid: Solid
    let color: Int
    let position: Point3
    let size: Point3
    let turn: simd_quatf

    private struct Vertex {
        var x, y, z, nx, ny, nz, u, v: Float
    }

    /// Bake parts that keep the same relative position into one mesh, drawn in a single call.
    @MainActor static func merge(_ parts: [Placement], tint: (Int) -> Float) -> MeshResource? {
        var descriptor = LowLevelMesh.Descriptor()
        descriptor.vertexCapacity = parts.reduce(0) { $0 + $1.solid.points.count }
        descriptor.indexCapacity = parts.reduce(0) { $0 + $1.solid.indices.count }
        descriptor.indexType = .uint32
        descriptor.vertexAttributes = [
            .init(semantic: .position, format: .float3, offset: 0),
            .init(semantic: .normal, format: .float3, offset: 12),
            .init(semantic: .uv0, format: .float2, offset: 24),
        ]
        descriptor.vertexLayouts = [.init(bufferIndex: 0, bufferStride: MemoryLayout<Vertex>.stride)]
        guard descriptor.vertexCapacity > 0, let mesh = try? LowLevelMesh(descriptor: descriptor) else { return nil }

        var low = Point3(repeating: .infinity)
        var high = -low
        mesh.withUnsafeMutableBytes(bufferIndex: 0) { raw in
            let vertices = raw.bindMemory(to: Vertex.self)
            var next = 0
            for part in parts {
                let u = tint(part.color)
                let turn = simd_float3x3(part.turn)
                for point in part.solid.points {
                    let p = part.position + turn * (point.position * part.size)
                    let n = simd_normalize(turn * (point.normal / part.size))
                    low = simd_min(low, p)
                    high = simd_max(high, p)
                    vertices[next] = Vertex(x: p.x, y: p.y, z: p.z, nx: n.x, ny: n.y, nz: n.z, u: u, v: 0.5)
                    next += 1
                }
            }
        }
        mesh.withUnsafeMutableIndices { raw in
            let indices = raw.bindMemory(to: UInt32.self)
            var next = 0
            var base: UInt32 = 0
            for part in parts {
                for index in part.solid.indices {
                    indices[next] = base + index
                    next += 1
                }
                base += UInt32(part.solid.points.count)
            }
        }
        mesh.parts.replaceAll([
            .init(indexCount: descriptor.indexCapacity, topology: .triangle, bounds: .init(min: low, max: high))
        ])
        return try? MeshResource(from: mesh)
    }
}

@MainActor final class Diorama: ARView {
    private let world = AnchorEntity(world: .zero)
    private let island = Entity()
    private let weather = Entity()
    private let camera = PerspectiveCamera()
    private let light = DirectionalLight()
    private var materials: [Int: SimpleMaterial] = [:]
    // Merged parts share one material and look up their color in a one-row palette.
    private struct Batch: Hashable {
        let parent: Entity
        let unlit: Bool
    }
    private var batches: [Batch: [Placement]] = [:]
    private var palette: [Int: Int] = [:]
    private var yaw: Float = -0.18
    private var zoom: Float = 1
    private let rotationPan = UIPanGestureRecognizer()
    private var tick: CADisplayLink?
    private var lastTimestamp: CFTimeInterval?
    private var motions: [(Float) -> Void] = []
    private var time: Float = 0
    private struct Reaction {
        let duration: Float
        // Progress 1 also restores the resting pose when interrupted.
        let update: (Float) -> Void
    }
    private var reactions: [Entity: (Diorama) -> Reaction] = [:]
    private var playing: [Entity: (start: Float, reaction: Reaction)] = [:]
    private var drops: [Entity] = []
    private var accentFlowers: [Entity] = []
    private var showerStart: Float?
    private var objects: [String: Entity] = [:]
    private(set) var land: Landscape?
    var picked: (String) -> Void = { _ in }
    var water: Int?

    required init(frame: CGRect) {
        super.init(frame: frame, cameraMode: .nonAR, automaticallyConfigureSession: false)
        // This stylized non-AR diorama does not need HDR, grounding shadows, or AR lighting passes.
        renderOptions = [
            .disableMotionBlur,
            .disableDepthOfField,
            .disableCameraGrain,
            .disableHDR,
            .disableGroundingShadows,
            .disableAREnvironmentLighting,
        ]
        scene.addAnchor(world)
        for entity in [island, weather, camera, light] { world.addChild(entity) }
        camera.camera.fieldOfViewInDegrees = 36
        light.look(at: .zero, from: [-4, 8, 5], relativeTo: world)
        light.shadow = DirectionalLightComponent.Shadow(maximumDistance: 18, depthBias: 1)
        rotationPan.addTarget(self, action: #selector(drag))
        rotationPan.maximumNumberOfTouches = 1
        addGestureRecognizer(rotationPan)
        addGestureRecognizer(UIPinchGestureRecognizer(target: self, action: #selector(pinch)))
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tap)))
        isAccessibilityElement = false
    }
    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    private var composedSize = CGSize.zero
    override func layoutSubviews() {
        super.layoutSubviews()
        if bounds.size != composedSize { compose() }
    }
    func compose() {
        guard bounds.width > 1, bounds.height > 1 else { return }
        composedSize = bounds.size
        let ratio = Float(bounds.width / max(1, bounds.height))
        let d: Float = 11.4 / zoom * max(1, 0.87 / max(0.5, ratio))
        camera.look(at: [0, 0.57, 0], from: [0, 0.57 + d * 0.49, d * 0.872], relativeTo: world)
        island.orientation = simd_quatf(angle: yaw, axis: [0, 1, 0])
    }
    override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        if gestureRecognizer === rotationPan {
            // Let the surrounding ScrollView handle vertical swipes over the garden.
            let velocity = rotationPan.velocity(in: self)
            return abs(velocity.x) > abs(velocity.y)
        }
        return super.gestureRecognizerShouldBegin(gestureRecognizer)
    }
    @objc private func drag(_ recognizer: UIPanGestureRecognizer) {
        turn(by: recognizer.translation(in: self).x)
        recognizer.setTranslation(.zero, in: self)
    }
    func turn(by points: CGFloat) {
        yaw += Float(points) * 0.012
        compose()
    }
    @objc private func pinch(_ recognizer: UIPinchGestureRecognizer) {
        guard recognizer.scale.isFinite, recognizer.scale > 0 else { return }
        zoom(by: recognizer.scale)
        recognizer.scale = 1
    }
    func zoom(by scale: CGFloat) {
        zoom = min(2.6, max(0.8, zoom * Float(scale)))
        compose()
    }
    @objc private func tap(_ recognizer: UITapGestureRecognizer) {
        if let name = touch(recognizer.location(in: self)) { picked(name) }
    }
    /// Play the reaction of whatever is here and return its name.
    func touch(_ point: CGPoint) -> String? {
        guard let hit = entity(at: point) else { return nil }
        react(to: hit)
        return hit.name
    }

    private func react(to hit: Entity) {
        guard tick != nil else { return }
        playing[hit]?.reaction.update(1)
        let reaction =
            reactions[hit]?(self)
            ?? Reaction(duration: 0.59) { p in
                hit.scale = .init(repeating: 1 + max(0, sin(p * .pi)) * 0.18)
            }
        reaction.update(0)
        playing[hit] = (time, reaction)
    }

    private func stopReactions() {
        for effect in playing.values { effect.reaction.update(1) }
        playing.removeAll()
    }

    func setMotion(_ enabled: Bool) {
        if !enabled {
            guard moving || tick != nil else { return }
            tick?.invalidate()
            tick = nil
            lastTimestamp = nil
            stopReactions()
            showerStart = nil
            drops.forEach { $0.isEnabled = false }
        } else if tick == nil && window != nil && !isHidden {
            let timer = CADisplayLink(target: self, selector: #selector(step))
            // This rate applies only to the live garden's ambient animation.
            let target: Float = ProcessInfo.processInfo.isLowPowerModeEnabled ? 30 : 60
            timer.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: target, preferred: target)
            // Use .default so ambient 3D updates yield while a ScrollView is actively tracking at 120Hz.
            timer.add(to: .main, forMode: .default)
            tick = timer
        }
        moving = enabled
    }
    private var moving = true
    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil {
            setMotion(moving)
        } else {
            tick?.invalidate()
            tick = nil
            lastTimestamp = nil
        }
    }
    @objc private func step(_ timer: CADisplayLink) {
        let delta: CFTimeInterval
        if let lastTimestamp {
            delta = timer.targetTimestamp - lastTimestamp
        } else {
            delta = timer.targetTimestamp - timer.timestamp
        }
        lastTimestamp = timer.targetTimestamp
        time += Float(min(0.1, max(0, delta)))
        motions.forEach { $0(time) }
        for (entity, effect) in playing {
            let p = min(1, (time - effect.start) / effect.reaction.duration)
            effect.reaction.update(p)
            if p == 1 { playing[entity] = nil }
        }
        if let start = showerStart {
            let p = time - start
            for (i, drop) in drops.enumerated() {
                let t = p - Float(i % 6) * 0.1
                drop.isEnabled = t >= 0 && t < 0.82
                drop.position.y = 2.1 - 3 * t * t
            }
            if p > 1.4 { showerStart = nil }
        }
    }
    func shower() {
        guard tick != nil else { return }
        showerStart = time
        if let plant = objects["Seed"] { react(to: plant) }
    }

    private func group(
        _ name: String, _ p: Point3, _ size: Point3, parent: Entity? = nil, extraShapes: [ShapeResource] = []
    ) -> Entity {
        let e = Entity()
        e.position = p
        e.name = name
        let box = ShapeResource.generateBox(size: size).offsetBy(translation: [0, size.y / 2, 0])
        e.components.set(CollisionComponent(shapes: [box] + extraShapes))
        (parent ?? island).addChild(e)
        objects[name] = e
        return e
    }

    /// Add a part that never moves relative to its parent. `build` merges these.
    private func part(
        _ parent: Entity, _ color: Int, _ p: Point3, _ size: Point3,
        box: Bool = false, tilt: Float = 0, unlit: Bool = false
    ) {
        let placement = Placement(
            solid: .fitting(size, box: box), color: color, position: p, size: size,
            turn: simd_quatf(angle: tilt, axis: [0, 0, 1]))
        batches[Batch(parent: parent, unlit: unlit), default: []].append(placement)
        if palette[color] == nil { palette[color] = palette.count }
    }

    /// Add a part that animates, appears or disappears on its own.
    private func piece(
        _ parent: Entity, _ color: Int, _ p: Point3, _ size: Point3, tilt: Float = 0
    ) -> ModelEntity {
        let material =
            materials[color] ?? SimpleMaterial(color: UIColor(rgb: color), roughness: 0.86, isMetallic: false)
        materials[color] = material
        let model = ModelEntity(mesh: Solid.fitting(size, box: false).mesh, materials: [material])
        model.position = p
        model.scale = size
        if tilt != 0 { model.orientation = simd_quatf(angle: tilt, axis: [0, 0, 1]) }
        parent.addChild(model)
        return model
    }

    private func mergeParts() {
        defer { batches.removeAll() }
        let width = max(1, palette.count)
        var pixels = [UInt8](repeating: 255, count: width * 4)
        for (color, column) in palette {
            pixels[column * 4] = UInt8(color >> 16 & 255)
            pixels[column * 4 + 1] = UInt8(color >> 8 & 255)
            pixels[column * 4 + 2] = UInt8(color & 255)
        }
        // Uncompressed and without mipmaps, so neighboring colors never blend.
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
            let provider = CGDataProvider(data: Data(pixels) as CFData),
            let image = CGImage(
                width: width, height: 1, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                space: space, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent),
            let texture = try? TextureResource(
                image: image, options: .init(semantic: .color, compression: .none, mipmapsMode: .none))
        else { return }
        var lit = SimpleMaterial(color: .white, roughness: 0.86, isMetallic: false)
        lit.color = .init(tint: .white, texture: .init(texture))
        var glowing = UnlitMaterial(color: .white)
        glowing.color = .init(tint: .white, texture: .init(texture))
        for (batch, parts) in batches {
            let mesh = Placement.merge(parts) { (Float(palette[$0] ?? 0) + 0.5) / Float(width) }
            guard let mesh else { continue }
            batch.parent.addChild(ModelEntity(mesh: mesh, materials: batch.unlit ? [glowing] : [lit]))
        }
    }

    func build(_ l: Landscape) {
        // Watering and check-ins only change the number of small flowers.
        // Keep the scene, its gestures and any in-progress reactions intact.
        var previous = land
        previous?.enrichment = l.enrichment
        land = l
        if previous == l {
            for (i, flower) in accentFlowers.enumerated() { flower.isEnabled = i < l.enrichment }
            return
        }
        stopReactions()
        reactions.removeAll()
        island.children.removeAll()
        weather.children.removeAll()
        motions.removeAll()
        objects.removeAll()
        drops.removeAll()
        accentFlowers.removeAll()
        showerStart = nil
        let snowy = l.holiday == .christmas
        light.light.color = snowy ? UIColor(rgb: 0xEFF6FF) : UIColor(red: 1, green: 0.90, blue: 0.78, alpha: 1)
        light.light.intensity = l.night ? 480 : 1650
        environment.lighting.intensityExponent = l.night ? -1.35 : -0.18
        let sky = snowy ? 0x9EBEDC : (l.drizzle ? 0xBFD9DA : 0xBCE7EF)
        environment.background = .color(UIColor(rgb: l.night ? 0x223659 : sky))
        let ground = snowy ? 0xDFEFFB : [0x9DBE96, 0xA5D960, 0x94CF55, 0xC7BE53][min(3, max(0, l.season))]
        part(island, 0x955638, [0, -0.52, 0], [6.1, 0.96, 5.6])
        part(island, 0xD09257, [0, -0.31, 0], [6.44, 0.64, 5.95])
        part(island, ground, [0, -0.13, 0], [6.52, 0.5, 6.08])
        for i in 0..<22 {
            let a = Float(i) * 0.2856
            let edge = i.isMultiple(of: 2) ? (snowy ? 0xF5FCFF : 0x669F56) : ground
            part(island, edge, [3 * cos(a), -0.14, 2.78 * sin(a)], [0.56, 0.36, 0.55])
        }
        for i in 0..<13 {
            let a = Float(i) * 0.24
            let x = cos(a) * 2.49
            let z = -sin(a) * 2.16
            let hedge = snowy ? 0x408569 : (i.isMultiple(of: 2) ? 0x559957 : 0x7BB74A)
            part(island, hedge, [x, 0.19, z], [0.85, 0.83, 0.84])
            if snowy { part(island, 0xEFFAFF, [x, 0.508, z], [0.65, 0.261, 0.66]) }
        }
        cottage(hasBluebird: l.stage >= 7, snowy: snowy)
        for i in 0..<9 {
            let x = Float(i) * 0.45 - 1.8
            part(island, 0xFFE1B2, [x, 0.39, -1.88], [0.16, 0.8, 0.15], box: true)
        }
        part(island, 0xF3C494, [0, 0.48, -1.93], [3.9, 0.13, 0.1], box: true)
        let bed = group("Seed", [-0.29, 0.1, 1.36], [0.95, 0.72, 0.83])
        part(bed, 0xAD6744, [0, 0, 0], [1.08, 0.25, 0.86])
        if l.stage == 0 { part(bed, 0xFFE891, [0, 0.15, 0], [0.26, 0.31, 0.21], tilt: -0.32) }
        for i in 0..<20 {
            let a = Float(i) * 2.4
            let drop = piece(
                island, 0x87EFFF, [-0.29 + cos(a) * 0.54, 2, 1.36 + sin(a) * 0.48], [0.07, 0.16, 0.07])
            drop.isEnabled = false
            drops.append(drop)
        }
        for i in 0..<7 {
            let a = Float(i) * 0.85
            let dot = piece(island, 0xFFF488, [2.2 * cos(a), 0.8, 1.98 * sin(a)], [0.065, 0.065, 0.065])
            dot.model?.materials = [UnlitMaterial(color: .init(rgb: 0xFFF586))]
            motions.append { t in dot.position.y = 0.78 + 0.32 * sin(t + a) }
        }
        grow(l, bed: bed)
        mergeParts()
        // Place animated objects separately even if Reduce Motion keeps the display link off.
        motions.forEach { $0(time) }
        compose()
    }

    private func flower(_ e: Entity, _ p: Point3, _ c: Int, full: Bool = false) {
        part(e, 0x46863E, p + [0, 0.17, 0], [0.049, 0.46, 0.049], box: true)
        part(e, 0x70B838, p + [0.09, 0.21, 0], [0.27, 0.12, 0.12], tilt: 0.64)
        if full {
            for j in 0..<5 {
                let a = Float(j) * 1.2566
                part(e, c, p + [0.107 * cos(a), 0.42 + 0.095 * sin(a), -0.038 * sin(a)], [0.16, 0.16, 0.135])
            }
            part(e, 0xFFC134, p + [0, 0.42, 0.09], [0.147, 0.14, 0.14])
        } else {
            part(e, c, p + [0, 0.4, 0], [0.21, 0.23, 0.19])
        }
    }

    private func tree(_ name: String, _ p: Point3, size: Float, pink: Bool = false) {
        let canopy = ShapeResource.generateSphere(radius: 0.91 * size).offsetBy(translation: [0, 1.44 * size, 0])
        let tree = group(name, p, [0.5, 1.35, 0.5] * size, extraShapes: [canopy])
        part(tree, 0x784532, [0, 0.64, 0] * size, [0.29, 1.56, 0.31] * size, box: true, tilt: 0.07)
        let crown = Entity()
        tree.addChild(crown)
        crown.position.y = 1.35 * size
        let colors =
            pink
            ? [0xFF8EAC, 0xFFB2C4, 0xF76496]
            : (land?.season == 3 ? [0xFFB33C, 0xF98342, 0xD65426] : [0x54AB69, 0x94CF52, 0x3F9460])
        for i in 0..<6 {
            let a = Float(i) * 1.2566
            let center: Point3 = i == 5 ? [0, 0.48, 0] : [0.39 * cos(a), 0.16 * cos(3 * a), 0.39 * sin(a)]
            part(crown, colors[i % 3], center * size, [1.07, 1.05, 1.07] * size)
            if pink {
                for j in 0..<4 {
                    let b = Float(j) * 1.55
                    part(
                        crown, j % 2 == 0 ? 0xFFF5D4 : 0xFFDBEE,
                        (center + [0.33 * cos(b), 0.36 * sin(b), 0.38]) * size,
                        [0.135, 0.15, 0.135] * size)
                }
            }
        }
        motions.append { t in crown.orientation = simd_quatf(angle: 0.038 * sin(t + p.x), axis: [0, 0, 1]) }
        let palette =
            pink
            ? [0xFF6092, 0xFFDBEE, 0xFFF5D4]
            : (land?.season == 3 ? [0xFFDB53, 0xFF9133, 0xE54621] : [0xC8EF58, 0x56CB71, 0xF9DD58])
        let leafSize: Point3 = (pink ? [0.17, 0.13, 0.07] : [0.22, 0.11, 0.07]) * max(0.9, size)
        // Making the leaves during a tap would drop a frame. Keep them ready, outside the scene.
        let drift = Entity()
        let leaves = (0..<10).map { piece(drift, palette[$0 % 3], .zero, leafSize) }
        reactions[tree] = { scene in
            tree.addChild(drift)
            return scene.rustle(tree, crown: crown, size: size, drift: drift, leaves: leaves, leafSize: leafSize)
        }
    }

    private func rustle(
        _ tree: Entity, crown: Entity, size: Float, drift: Entity, leaves: [Entity], leafSize: Point3
    ) -> Reaction {
        // Shed from the visible side even after the garden has been turned.
        let eye = camera.position(relativeTo: tree)
        let front = atan2(eye.z, eye.x)
        let falling = leaves.enumerated().map { i, leaf in
            (leaf, front + (Float(i) - 4.5) * 0.39 + Float.random(in: -0.14...0.14))
        }.shuffled()
        return Reaction(duration: 2.1) { p in
            crown.position.x = size * 0.11 * sin(10 * .pi * p) * max(0, 1 - 2 * p)
            if p == 1 {
                drift.removeFromParent()
                return
            }
            for (i, item) in falling.enumerated() {
                let t = (p - Float(i) * 0.025) / 0.77
                let (leaf, angle) = item
                leaf.isEnabled = t > 0 && t < 1
                guard leaf.isEnabled else { continue }
                let sway = 0.18 * sin(angle + 9 * t)
                let radius = 0.76 + 0.38 * sin(t * 2.3)
                let height = (1.42 + 0.28 * cos(angle * 3)) * (1 - t * t)
                leaf.position = [radius * cos(angle + sway), height, radius * sin(angle + sway)] * size
                leaf.orientation = simd_quatf(angle: angle + 5 * t + sway * 4, axis: [0, 0, 1])
                leaf.scale = leafSize * min(1, t * 12, (1 - t) * 6)
            }
        }
    }

    private enum VisitorEmote: CaseIterable { case hops, twirl, curious, heart }

    // Ears, twigs and wings have the same two pivots. Only the moving parts need separate meshes.
    @MainActor private struct VisitorModel {
        let body = Entity()
        let head = Entity()
        let left = Entity()
        let right = Entity()
        var sides: [(Float, Entity)] { [(-1, left), (1, right)] }
    }

    private func rabbit(_ model: VisitorModel) {
        part(model.body, 0xFFFAE6, [0, 0.21, 0], [0.43, 0.47, 0.43])
        let head = model.head
        head.position.y = 0.43
        part(head, 0xFFFAE6, [0, 0, 0.071], [0.48, 0.38, 0.4])
        for (a, ear) in model.sides {
            head.addChild(ear)
            ear.position = [0.09 * a, 0.13, 0]
            part(ear, 0xFFF6E1, [0.023 * a, 0.13, 0], [0.14, 0.41, 0.15], tilt: -a * 0.18)
            part(ear, 0xF89691, [0.023 * a, 0.13, 0.052], [0.074, 0.34, 0.084], tilt: -a * 0.18)
        }
        part(head, 0xFF888D, [0, -0.02, 0.28], [0.055, 0.04, 0.03])
    }

    private func snowman(_ model: VisitorModel) {
        let body = model.body, head = model.head
        let snow = 0xF2FAFF, coal = 0x282437, pine = 0x008669
        part(body, snow, [0, 0.25, 0], [0.62, 0.57, 0.59])
        part(body, coal, [0, 0.36, 0.275], [0.071, 0.071, 0.055])
        part(body, coal, [0, 0.22, 0.29], [0.071, 0.071, 0.055])
        part(body, pine, [0, 0.486, 0], [0.56, 0.145, 0.55])
        part(body, pine, [-0.15, 0.37, 0.231], [0.119, 0.29, 0.086], box: true, tilt: -0.26)
        part(body, 0xFFC341, [-0.175, 0.29, 0.236], [0.122, 0.043, 0.094], box: true, tilt: -0.26)
        head.position = [0, 0.68, 0.016]
        head.orientation = simd_quatf(angle: -0.29, axis: [1, 0, 0])
        part(head, snow, .zero, [0.51, 0.47, 0.49])
        // A red knit cap, snowy brim and a pom-pom leaning to one side.
        part(head, 0xD91E36, [0.022, 0.219, 0], [0.49, 0.347, 0.47], tilt: -0.17)
        part(head, 0xFFFCF1, [0, 0.15, 0], [0.55, 0.12, 0.52], tilt: -0.10)
        part(head, 0xFFFCF1, [0.132, 0.377, 0], [0.171, 0.171, 0.171])
        part(head, 0xFF7814, [0.016, -0.014, 0.29], [0.105, 0.101, 0.19])
        part(head, 0xFF8C10, [0.044, -0.012, 0.365], [0.061, 0.057, 0.118])
        for (side, arm) in model.sides {
            part(head, 0xFF9295, [0.155 * side, -0.028, 0.19], [0.076, 0.048, 0.033])
            body.addChild(arm)
            arm.position = [0.22 * side, 0.34, 0]
            part(arm, 0x723D26, [0.118 * side, 0.083, 0], [0.34, 0.049, 0.048], box: true, tilt: side * 0.62)
            part(arm, 0x723D26, [0.168 * side, 0.169, 0], [0.045, 0.127, 0.044], box: true, tilt: -side * 0.17)
        }
        for i in -2...2 {
            let x = Float(i)
            part(head, coal, [0.045 * x, -0.11 + 0.009 * x * x, 0.216 - 0.002 * x * x], [0.033, 0.033, 0.03])
        }
    }

    private func turkey(_ model: VisitorModel) {
        let body = model.body, head = model.head
        // Each feather and its contrasting tip are baked into the same mesh as the body.
        let colors = [0xB4262D, 0xEB5819, 0xA12B22, 0xE6531B]
        for i in -3...3 {
            let angle = Float(i) * 0.435
            let axis: Point3 = [sin(angle), cos(angle), 0]
            let root: Point3 = [0, 0.25, -0.185 - 0.016 * Float(abs(i))]
            part(body, colors[abs(i)], root + axis * 0.375, [0.292, 0.72, 0.148], tilt: -angle)
            part(body, 0xFFB91F, root + axis * 0.57 + [0, 0, 0.04], [0.217, 0.236, 0.094], tilt: -angle)
        }
        part(body, 0x80412B, [0, 0.323, 0.033], [0.63, 0.56, 0.58])
        part(body, 0xC67438, [0, 0.31, 0.19], [0.48, 0.45, 0.34])
        for (side, wing) in model.sides {
            part(body, 0xFF941A, [0.117 * side, 0.055, 0.165], [0.17, 0.094, 0.229])
            body.addChild(wing)
            wing.position = [0.245 * side, 0.422, 0.094]
            part(wing, 0x693025, [0.044 * side, -0.105, 0], [0.201, 0.38, 0.283], tilt: side * 0.41)
            part(wing, 0xA35728, [0.067 * side, -0.12, 0.085], [0.115, 0.246, 0.146], tilt: side * 0.41)
        }
        head.position = [0, 0.604, 0.21]
        head.orientation = simd_quatf(angle: -0.30, axis: [1, 0, 0])
        part(head, 0x9B4D2E, .zero, [0.46, 0.434, 0.425])
        part(head, 0xEF2635, [0.058, -0.123, 0.213], [0.105, 0.228, 0.104], tilt: 0.24)
        part(head, 0xFFBC16, [0, -0.022, 0.23], [0.188, 0.117, 0.172])
        motions.append { t in
            let bob = sin(3 * t)
            head.position = [0, 0.604 + 0.025 * bob, 0.21 - 0.026 * bob]
        }
    }

    private func visitor(_ kind: Holiday.Visitor) {
        let size: Point3
        let eye: Point3
        let liftAngle: Float
        var extraShapes: [ShapeResource] = []
        let model = VisitorModel()
        let pose = model.body, head = model.head
        pose.addChild(head)
        switch kind {
        case .rabbit:
            size = [0.6, 0.91, 0.58]
            eye = [0.096, 0.03, 0.26]
            liftAngle = 0.42
            rabbit(model)
        case .snowman:
            size = [0.70, 1.12, 0.63]
            eye = [0.096, 0.04, 0.221]
            liftAngle = -0.35
            extraShapes = [
                ShapeResource.generateBox(size: [0.98, 0.26, 0.14]).offsetBy(translation: [0, 0.46, 0])
            ]
            snowman(model)
        case .turkey:
            size = [0.78, 0.97, 0.72]
            eye = [0.099, 0.041, 0.192]
            liftAngle = -0.82
            // Keep the fan tappable without covering the seed bed or the bridge in front of it.
            extraShapes = [
                ShapeResource.generateBox(size: [1.4, 0.51, 0.15]).offsetBy(translation: [0, 0.61, -0.21])
            ]
            turkey(model)
        }
        let visitor = group(kind.rawValue, [0.39, 0.09, 1.57], size, extraShapes: extraShapes)
        visitor.addChild(pose)
        if kind == .rabbit {
            motions.append { t in visitor.position.y = 0.09 + 0.24 * max(0, sin(t * 2.3) - 0.46) }
        }
        let eyeColor = kind == .turkey ? 0x1B1220 : 0x412821
        let eyes = model.sides.map { side, _ in
            piece(head, eyeColor, [side * eye.x, eye.y, eye.z], [0.056, 0.064, 0.05])
        }
        let restingHead = head.orientation

        let heart = Entity()
        visitor.addChild(heart)
        heart.components.set(BillboardComponent())
        for a: Float in [-1, 1] {
            part(heart, 0xFA446E, [0.065 * a, 0, 0], [0.21, 0.34, 0.12], tilt: -a * 0.65)
        }
        heart.isEnabled = false

        var lastEmote: VisitorEmote?
        reactions[visitor] = { _ in
            let emote = VisitorEmote.allCases.filter { $0 != lastEmote }.randomElement() ?? .hops
            lastEmote = emote
            return Reaction(duration: 1.3) { p in
                let up = max(0, sin(p * .pi))
                switch emote {
                case .hops:
                    let t = (2 * p).truncatingRemainder(dividingBy: 1)
                    pose.position.y = 4 * t * (1 - t) * (p < 0.5 ? 0.43 : 0.29)
                    pose.orientation = simd_quatf(angle: 0.25 * sin(2 * .pi * p), axis: [0, 0, 1])
                case .twirl:
                    pose.position.y = 0.28 * up
                    let turn = 2 * .pi * p * p * (3 - 2 * p)
                    pose.orientation = simd_quatf(angle: turn, axis: [0, 1, 0])
                case .curious:
                    head.orientation = simd_quatf(angle: 0.52 * up, axis: [0, 0, 1]) * restingHead
                    let flick = 0.42 * sin(6 * .pi * p)
                    model.left.orientation = simd_quatf(angle: up * (liftAngle + flick), axis: [0, 0, 1])
                    model.right.orientation = simd_quatf(angle: up * (flick - liftAngle), axis: [0, 0, 1])
                case .heart:
                    for eye in eyes { eye.scale.y = 0.064 - 0.05 * min(1, up * 1.4) }
                    heart.isEnabled = up > 0
                    guard heart.isEnabled else { return }
                    heart.position = [0.12 * sin(5 * p), size.y + 0.06 + 0.59 * p, 0.08]
                    heart.scale = .init(repeating: min(1, 2 * up))
                }
            }
        }
    }

    private func wildlife(_ land: Landscape) {
        visitor(land.holiday.visitor)
        if land.stage >= 4 {
            for i in 0..<3 {
                let bug = group("Butterflies", [-1.3, 1, 1.6], [0.4, 0.32, 0.4])
                for a: Float in [-1, 1] {
                    let wing = piece(
                        bug, i == 0 ? 0x955EFC : 0xFF971E, [a * 0.083, 0, 0], [0.15, 0.26, 0.097], tilt: -a * 0.54)
                    motions.append { t in wing.scale.x = 0.11 + 0.087 * sin(t * 10) }
                }
                let offset = Float(i) * 1.93
                motions.append { t in
                    bug.position = [
                        1.54 * cos(t * 0.42 + offset), 1 + 0.25 * sin(t * 1.8 + offset),
                        1.51 + 0.51 * sin(t * 0.42 + offset),
                    ]
                }
            }
        }
    }

    private func bluebird(on home: Entity, perch: Point3) {
        let bird = group("Bluebird", perch, [0.68, 0.61, 0.52], parent: home)
        part(bird, 0x3780C6, [0, 0.225, 0], [0.44, 0.39, 0.4])
        let head = Entity()
        bird.addChild(head)
        head.position = [0.092, 0.405, 0.07]
        part(head, 0x83DEF8, .zero, [0.33, 0.32, 0.32])
        part(head, 0xF78612, [0.188, -0.02, 0.07], [0.21, 0.09, 0.11])
        part(head, 0x181628, [0.038, 0.03, 0.15], [0.06, 0.065, 0.06])
        part(head, 0x181628, [0.125, 0.03, -0.09], [0.06, 0.065, 0.06])
        var wings: [Entity] = []
        for side: Float in [-1, 1] {
            part(bird, 0xF78612, [0.01, 0.03, 0.08 * side], [0.125, 0.064, 0.076])
            let wing = Entity()
            wing.position = [-0.04, 0.26, 0.14 * side]
            bird.addChild(wing)
            part(wing, 0x285BA5, [-0.03, -0.09, 0.05 * side], [0.23, 0.25, 0.11], tilt: -0.35)
            wings.append(wing)
        }
        motions.append { t in head.orientation = simd_quatf(angle: 0.12 * sin(3 * t), axis: [0, 0, 1]) }
        reactions[bird] = { _ in
            Reaction(duration: 1.1) { p in
                let lift = max(0, sin(p * .pi))
                bird.position = perch + [-0.27, 0.42, 0.16] * lift
                let flap = lift * (1.35 + 0.95 * sin(10 * .pi * p))
                wings[0].orientation = simd_quatf(angle: flap, axis: [1, 0, 0])
                wings[1].orientation = simd_quatf(angle: -flap, axis: [1, 0, 0])
            }
        }
    }

    private func splash(in pond: Entity) {
        // Ready before the first tap, for the same reason as the leaves.
        let spray = Entity()
        spray.position.y = 0.12
        let ripple = Entity()
        spray.addChild(ripple)
        for i in 0..<12 {
            let a = Float(i) * .pi / 6
            let glint = piece(ripple, 0xD9FBFF, [0.73 * sin(a), 0, 0.76 * cos(a)], [0.32, 0.026, 0.05])
            glint.orientation = simd_quatf(angle: a, axis: [0, 1, 0])
        }
        let drops = (0..<7).map { _ in piece(spray, 0x8FEFFF, .zero, [0.093, 0.14, 0.093]) }
        reactions[pond] = { _ in
            pond.addChild(spray)
            return Reaction(duration: 1.15) { p in
                if p == 1 {
                    spray.removeFromParent()
                    return
                }
                let radius = 0.12 + 0.88 * p
                ripple.scale = [radius, 1, radius]
                ripple.position.y = -0.05 * p * p
                for (i, drop) in drops.enumerated() {
                    let t = p * (i.isMultiple(of: 2) ? 1.6 : 2)
                    let a = Float(i) * 2 * .pi / Float(drops.count)
                    drop.isEnabled = t < 1
                    drop.position = [0.47 * t * cos(a), 2.2 * t * (1 - t), 0.47 * t * sin(a)]
                }
            }
        }
    }

    private func grow(_ l: Landscape, bed: Entity) {
        let s = l.stage
        let colors = [0xFF5E73, 0xFECE38, 0xFFF8EC, 0xBB76F9]
        if s == 1 {
            for a: Float in [-1, 1] {
                part(bed, 0x4BB13B, [a * 0.15, 0.39, 0], [0.47, 0.21, 0.17], tilt: a * 0.71)
            }
        }
        if s >= 2 { flower(bed, [0, 0.18, 0], 0xFFFAF1, full: true) }
        if s >= 3 {
            for i in 0..<(s >= 8 ? 32 : s >= 4 ? 12 : 4) {
                let a = Float(i) * 2.4
                var x = 1.55 + 0.85 * cos(a) * cos(a * 0.71)
                if i % 2 == 0 { x = -x }
                if x > 0 && s >= 7 { x *= -1 }
                let z = 1.02 + 0.95 * sin(a)
                flower(island, [x, 0.046, z], colors[i % 4], full: i % 5 == 0)
            }
        }
        if s >= 5 {
            let path = group("Stone path", [0, 0.09, 1.6], [0.65, 0.2, 2.2])
            for i in 0..<7 {
                let a = Float(i)
                part(
                    path, i % 2 == 0 ? 0xFFE1AB : 0xDDAB84, [0.22 * sin(a * 0.88), -a * 0.019, a * 0.34 - 0.88],
                    [0.56, 0.12, 0.36])
            }
        }
        if s >= 6 {
            tree(
                s >= 9 ? "Blossom tree" : "Young tree", [-1.92, 0.05, -0.28], size: s >= 9 ? 1.17 : 0.68,
                pink: s >= 9)
        }
        if s >= 7 {
            let pond = group("Bird pond", [1.79, 0.073, 0.78], [1.66, 0.22, 1.88])
            splash(in: pond)
            part(pond, 0xC4AD88, [0, -0.046, 0], [1.96, 0.2, 2.06])
            let pool = piece(pond, 0x51CBDC, [0, 0.028, 0], [1.75, 0.165, 1.91])
            motions.append { t in pool.scale.x = 1.75 + 0.043 * sin(2 * t) }
            for i in 0..<6 {
                let a = Float(i) * 1.04
                part(pond, 0xFFFEF1, [0.51 * cos(a), 0.112, 0.31 * sin(a)], [0.15, 0.018, 0.058])
                if s >= 12 {
                    let p: Point3 = [0.6 * cos(a), 0.1, 0.69 * sin(a)]
                    part(pond, 0x4B9C57, p, [0.43, 0.07, 0.41])
                    part(pond, 0xFF82C8, p + [0, 0.11, 0], [0.22, 0.19, 0.21])
                }
            }
        }
        if s >= 10 {
            let bridge = group("Footbridge", [1.32, 0.054, 1.97], [1.43, 0.56, 0.76])
            part(bridge, 0x4EBEE8, [0, -0.043, -0.16], [0.71, 0.18, 1.96], tilt: 0)
            for j in -3...3 {
                let x = Float(j)
                part(bridge, 0xB15D36, [x * 0.19, 0.24 - x * x * 0.016, 0], [0.18, 0.14, 0.71], box: true)
                if j % 3 == 0 {
                    for a: Float in [-1, 1] {
                        part(bridge, 0x713926, [x * 0.19, 0.39, a * 0.29], [0.09, 0.48, 0.09], box: true)
                    }
                }
            }
        }
        if s >= 11 {
            for i in 0..<5 {
                let a = 0.75 + Float(i) * 0.28
                tree("Woodland", [2.45 * cos(a), 0.03, -2.14 * sin(a)], size: i % 2 == 0 ? 0.78 : 0.97)
            }
        }
        if s >= 13 {
            let spring = group("Crystal spring", [2.52, 0.05, 0.29], [0.59, 1.16, 0.63])
            for i in -1...1 {
                part(
                    spring, i == 0 ? 0xAB7CF3 : 0x7DD9FF, [Float(i) * 0.26, 0.43, 0],
                    [0.24, i == 0 ? 1.42 : 0.91, 0.27], box: true, tilt: -Float(i) * 0.36)
            }
        }
        if s >= 14 {
            tree("Anniversary grove", [-1.67, 0.01, -1.72], size: 1.38)
            // The front garland grows another light each year, then rotates its palette.
            let years = max(20, l.years)
            let palette = years % colors.count
            let lights = min(22, 11 + (years - 20))
            for i in 0..<lights {
                let a = 0.24 + Float(i) * 2.65 / Float(lights - 1)
                let p: Point3 = [3.02 * cos(a), 0.09, 2.87 * sin(a)]
                part(island, colors[(palette + i) % colors.count], p, [0.19, 0.24, 0.19], unlit: true)
                part(island, 0x875328, p + [0, 0.13, 0], [0.18, 0.06, 0.18])
            }
            for i in 0...min(16, years - 20) {
                let a = Float(i) * 0.33
                part(
                    island, colors[(palette + i) % colors.count], [2.64 * cos(a), 0.54, -2.41 * sin(a)],
                    [0.27, 0.28, 0.27])
            }
        }
        wildlife(l)
        for (i, id) in l.plots.prefix(6).enumerated() {
            let a = 0.68 + Float(i) * 0.36
            let e = group(id, [2.57 * cos(a), 0.01, 2.37 * sin(a)], [0.59, 0.73, 0.48])
            part(e, 0xB25332, [0, 0.16, 0], [0.46, 0.36, 0.42], box: true)
            flower(e, [0, 0.27, 0], colors[i % 4], full: true)
        }
        for (i, id) in l.ornaments.prefix(10).enumerated() {
            if id.hasPrefix("Memorial") {
                tree(id, [1.84, 0.07, -0.35], size: 1.05)
            } else {
                let a = 0.46 + Float(i) * 0.25
                let e = group(id, [2.88 * cos(a), 0.01, 2.71 * sin(a)], [0.51, 0.72, 0.43])
                if id.hasPrefix("Rose") {
                    flower(e, [0, 0.08, 0], 0xFD4162, full: true)
                } else {
                    part(e, 0x793D2C, [0, 0.24, 0], [0.065, 0.51, 0.07], box: true)
                    part(e, 0xFFE060, [0, 0.52, 0], [0.249, 0.32, 0.26], box: true)
                    part(e, colors[i % 4], [0, 0.72, 0], [0.32, 0.12, 0.33])
                }
            }
        }
        for i in 0..<12 {
            let a = Float(i) * 0.48
            let flower = piece(island, colors[i % 4], [2.84 * cos(a), 0.13, 2.65 * sin(a)], [0.18, 0.19, 0.16])
            flower.isEnabled = i < l.enrichment
            accentFlowers.append(flower)
        }
        if l.holiday == .christmas {
            snowfall()
        } else if l.drizzle {
            for i in 0..<21 {
                let a = Float(i) * 2.4
                let rain = piece(island, 0xCBF8FF, [3.1 * cos(a), 2, 2.95 * sin(a)], [0.029, 0.18, 0.027])
                motions.append { t in rain.position.y = 3.4 - (a + t * 2).truncatingRemainder(dividingBy: 3.4) }
            }
        }
    }

    private func snowfall() {
        // Six meshes at different depths drift past the island, independent of its rotation.
        // Duplicate each band one period below itself so the wrap happens outside the camera.
        let period: Float = 12
        for i in 0..<6 {
            let band = Entity()
            weather.addChild(band)
            let depth = Float(i) - 2.6
            for j in 0..<14 {
                let x = Float.random(in: -5.4...5.4)
                let y = (Float(j) + Float.random(in: 0..<1)) * period / 14
                let z = depth + Float.random(in: -0.25...0.25)
                let diameter = Float.random(in: 0.036...0.079)
                for height in [y, y - period] {
                    part(band, 0xF9FDFF, [x, height, z], .init(repeating: diameter), unlit: true)
                }
            }
            let phase = Float(i) * 2.4
            let speed: Float = 0.66 + Float(i) * 0.085
            motions.append { t in
                let fall = (phase + t * speed).truncatingRemainder(dividingBy: period)
                let drift = 0.21 * sin(phase + t * speed) + 0.13 * sin(t * 0.56)
                band.position = [drift, period / 2 - fall, 0]
            }
        }
    }

    private func cottage(hasBluebird: Bool, snowy: Bool) {
        let home = group("Cottage", [0, 0.08, -0.69], [2.45, 2.48, 1.78])
        part(home, 0xFAD79B, [0, 0.76, 0], [2.27, 1.52, 1.74], box: true)
        part(home, 0xFFDFAB, [0, 1.39, 0], [1.57, 1.57, 1.67], box: true, tilt: .pi / 4)
        part(home, 0xA65340, [0.76, 2.01, -0.28], [0.4, 1.12, 0.45], box: true)
        part(home, 0x793C3A, [0.76, 2.59, -0.28], [0.55, 0.19, 0.59], box: true)
        for i in 0..<3 {
            let puff = piece(home, 0xF7F4DF, [0.8, 2.83, -0.28], [0.19, 0.16, 0.17])
            motions.append { t in
                let v = (t * 0.28 + Float(i) / 3).truncatingRemainder(dividingBy: 1)
                puff.position = [0.79 + v * v * 0.85, 2.72 + v * 0.88, -0.28]
                puff.scale = .init(repeating: max(0.001, 0.29 * sin(v * .pi)))
            }
        }
        for sign: Float in [-1, 1] {
            let angle = -sign * 0.71
            part(home, 0x773C33, [sign * 0.68, 1.85, 0], [1.97, 0.19, 2.24], box: true, tilt: angle)
            for row in 0..<4 {
                for col in 0..<6 {
                    let u = Float(row)
                    let color = [0xDB5340, 0xF06B42, 0xC8423A][(row + col * col) % 3]
                    part(
                        home, color, [sign * (0.23 + 0.35 * u), 2.39 - 0.30 * u, Float(col) * 0.36 - 0.9],
                        [0.62, 0.19, 0.423], box: true, tilt: angle)
                }
            }
            if snowy {
                let drifts: [Float] = [1.1, 0.79, 1.31, 1.14, 0.87, 1.23]
                for (col, length) in drifts.enumerated() {
                    let x = 0.035 + 0.38 * length
                    part(
                        home, 0xF3FBFF, [sign * x, 2.72 - 0.86 * x, Float(col) * 0.36 - 0.9],
                        [length, 0.19, 0.52], tilt: angle)
                }
            }
            let x = sign * 0.74
            part(home, 0x824438, [x, 0.83, 0.89], [0.52, 0.61, 0.11], box: true)
            window(home, [x, 0.84, 0.95], [0.39, 0.47, 0.065])
            part(home, 0x914733, [x, 0.48, 1], [0.67, 0.19, 0.29], box: true)
            for j in -1...1 {
                part(home, 0x508438, [x + 0.19 * Float(j), 0.63, 1.04], [0.26, 0.2, 0.27])
                part(home, j == 0 ? 0xFFF48C : 0xFF7294, [x + 0.19 * Float(j), 0.72, 1.11], [0.15, 0.15, 0.15])
            }
        }
        // The ridge caps and the bird's feet share one surface in cottage coordinates.
        let ridgeHeight: Float = 2.69
        for col in 0..<6 {
            let color = snowy ? 0xF3FBFF : (col.isMultiple(of: 2) ? 0xDB5340 : 0xF06B42)
            part(
                home, color,
                [0, ridgeHeight - 0.06, Float(col) * 0.36 - 0.9], [0.19, 0.12, 0.37], box: true)
        }
        if hasBluebird { bluebird(on: home, perch: [0, ridgeHeight, 0.18]) }

        part(home, 0x77382A, [0, 0.57, 0.92], [0.76, 1.14, 0.13], box: true)
        part(home, 0xFFDC73, [0, 0.6, 0.99], [0.56, 0.88, 0.02], box: true, unlit: true)
        let hinge = Entity()
        home.addChild(hinge)
        hinge.position = [-0.305, 0, 1.05]
        part(hinge, 0x278879, [0.305, 0.61, 0], [0.61, 0.92, 0.1], box: true)
        part(hinge, 0xFFCA4F, [0.485, 0.53, 0.09], [0.1, 0.1, 0.1])
        reactions[home] = { _ in
            Reaction(duration: 1.6) { p in
                let open = min(1, max(0, sin(p * .pi)) * 1.45)
                hinge.orientation = simd_quatf(angle: -1.22 * open, axis: [0, 1, 0])
            }
        }
        part(home, 0xFFD9A6, [0, 0.06, 1.13], [0.92, 0.17, 0.52], box: true)
        part(home, 0x6B3836, [0, 1.66, 0.86], [0.55, 0.55, 0.14])
        window(home, [0, 1.66, 0.94], [0.42, 0.42, 0.09], round: true)
    }

    private func window(_ home: Entity, _ p: Point3, _ size: Point3, round: Bool = false) {
        part(home, 0xFFDC73, p, size, box: !round, unlit: true)
        for s: Point3 in [[size.x, 0.045, 0.05], [0.045, size.y, 0.05]] {
            part(home, 0x945038, p + [0, 0, 0.05], s, box: true)
        }
    }
}

extension UIColor {
    fileprivate convenience init(rgb: Int) {
        self.init(
            red: CGFloat(rgb >> 16) / 255, green: CGFloat((rgb >> 8) & 255) / 255,
            blue: CGFloat(rgb & 255) / 255, alpha: 1)
    }
}
