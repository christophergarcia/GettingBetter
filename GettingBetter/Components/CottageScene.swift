import Combine
import Metal
import RealityKit
import SwiftUI

struct Landscape: Equatable {
    var space = HomeSpace.garden
    var stage = 0
    var years = 0
    var season = (Calendar.current.component(.month, from: Date()) % 12) / 3
    var scenery = Scenery()
    var night: Bool { scenery.sky == .night }
    var drizzle: Bool { scenery.weather == .rain && !snowy }
    var seasonalSnow = true
    var holiday = Holiday.ordinary
    var plots: [String] = []
    var ornaments: [String] = []
    var enrichment = 0
    var snowy: Bool {
        seasonalSnow && (space == .wilderness ? season == 0 : space == .garden && holiday == .christmas)
    }

    func displayed(for holiday: Holiday, discreet: Bool) -> Self {
        var result = self
        if discreet {
            result.stage = 0
            result.years = 0
            result.plots = []
            result.ornaments = []
            result.enrichment = 0
        }
        result.holiday = holiday
        if result.snowy { result.scenery.weather = .clear }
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
    let description: String
    let conditions: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var visible = true
    @State private var ready = false

    var body: some View {
        var current = scene
        current.frozen = scene.frozen || viewport.scrolling || !visible
        if !ready { current.onReady = { ready = true } }
        return current
            .onScrollVisibilityChange(threshold: 0.01) { visible = $0 }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(ready ? description : L("Preparing your space…"))
            .accessibilityValue(ready ? conditions : "")
            .overlay {
                if !ready {
                    VStack(spacing: 12) {
                        if reduceMotion || scene.quiet {
                            Image(systemName: scene.land.space.icon).font(.largeTitle)
                        } else {
                            ProgressView().controlSize(.large).tint(Color.fern)
                        }
                        Text(L("Preparing your space…"))
                            .font(.headline)
                            .multilineTextAlignment(.center)
                    }
                    .foregroundStyle(Color.fern)
                    .padding(16)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.fern.opacity(0.08).gradient, in: .rect)
                    .background(Color.cardSurface)
                    .accessibilityHidden(true)
                }
            }
    }
}

struct CottageScene: UIViewRepresentable {
    var land: Landscape
    var water: Int = 0
    var quiet = false
    var hidden = false
    var frozen = false
    var onReady: (() -> Void)?
    var picked: (String) -> Void = { _ in }
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.scenePhase) private var phase
    @Environment(\.appLocked) private var appLocked

    static func prepareRenderer() {
        SharedDiorama.shared.prepareRenderer()
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> DioramaHostView {
        DioramaHostView()
    }

    func updateUIView(_ view: DioramaHostView, context: Context) {
        view.onReady = onReady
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
    var onReady: (() -> Void)?
    private var opening: (any Cancellable)?

    // Scene updates precede drawing. Keep the cover through the first render cycle,
    // even when ambient animation is disabled or Relax temporarily takes the ARView.
    func waitForFirstFrame(of view: Diorama) {
        guard onReady != nil, opening == nil else { return }
        var started = false
        opening = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self, weak view] _ in
            guard let self, let view, view.superview === self, self.window != nil else { return }
            guard started else { started = true; return }
            self.opening = nil
            self.onReady?()
            self.onReady = nil
        }
    }

    // Stopping the display link alone leaves RealityKit drawing the same frame.
    // Retain the last rendered frame during a scroll or presentation.
    func freeze(_ view: Diorama) {
        guard view.superview === self else { return }
        view.setMotion(false)
        if onReady != nil {
            opening = nil
            view.removeFromSuperview()
            return
        }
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

@MainActor final class SharedDiorama {
    static let shared = SharedDiorama()

    struct HostState {
        var land: Landscape
        var water: Int
        var suspended: Bool
        var frozen: Bool
        var motion: Bool
        var picked: (String) -> Void
        var frameCamera: ((Diorama) -> Void)?
    }

    private struct HostEntry {
        let id: UUID
        weak var container: DioramaHostView?
        var state: HostState
    }

    private var diorama: Diorama?
    private var hosts: [HostEntry] = []
    private var preparing = false

    func prepareRenderer() {
        guard diorama == nil else { return }
        diorama = Diorama(frame: .zero)
    }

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
        guard let view = diorama else {
            // Commit the loading view before cold RealityKit setup. Recheck the active
            // host because a sheet or tab change may have superseded this request.
            guard !preparing else { return }
            preparing = true
            DispatchQueue.main.async {
                self.preparing = false
                guard let active = self.hosts.last, active.container != nil,
                      !active.state.suspended, !active.state.frozen else { return }
                self.prepareRenderer()
                self.apply(active)
            }
            return
        }
        container.clearStill()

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
        container.waitForFirstFrame(of: view)
        view.setMotion(state.motion)
        if let frameCamera = state.frameCamera { frameCamera(view) }
        else if reparented { view.compose() }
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

    static let curtain = Solid()
    static let peak = Solid(sides: 7)
    static let board = Solid(bevel: 1)
    static let stone = Solid(rings: 5, segments: 8)

    private init() {
        for p: Point3 in [[-0.5,-0.5,0], [0.5,-0.5,0], [-0.5,0.5,0], [0.5,0.5,0]] {
            points.append((p, [0,0,1]))
        }
        indices = [0,1,2,1,3,2]
    }

    /// Separate vertices per face give the peaks and evergreens crisp ridgelines.
    private init(sides: Int) {
        func rim(_ i: Int) -> Point3 {
            let a = Float(i) * 2 * .pi / Float(sides)
            return [0.5 * cos(a), -0.5, 0.5 * sin(a)]
        }
        for i in 0..<sides {
            let a = rim(i), b = rim(i + 1), tip: Point3 = [0, 0.5, 0]
            let n = simd_normalize(simd_cross(tip - a, b - a))
            for p in [a, tip, b] { points.append((p, n)) }
            for p in [a, b, [0, -0.5, 0]] { points.append((p, [0, -1, 0])) }
        }
        indices = points.indices.map(UInt32.init)
    }

    // Smooth circular courses for the tapering tower and its lantern gallery.
    static let drum = Solid(top: 1)
    static let course = Solid(top: 0.86)

    private init(top: Float) {
        let count = 28
        for i in 0...count {
            let angle = Float(i) * 2 * .pi / Float(count)
            let normal = Point3(cos(angle), 0, sin(angle))
            let side = simd_normalize(normal + [0, (1 - top) / 2, 0])
            points.append((normal * 0.5 + [0, -0.5, 0], side))
            points.append((normal * (top / 2) + [0, 0.5, 0], side))
        }
        addGrid(from: 0, columns: 1, rows: count)
        for cap in 0...1 {
            let n = Point3(0, cap == 0 ? -1 : 1, 0)
            for i in 0..<count {
                let base = UInt32(points.count)
                let a = i * 2 + cap
                points.append((n * 0.5, n))
                points.append((points[a].position, n))
                points.append((points[a + 2].position, n))
                indices += cap == 0 ? [base, base + 1, base + 2] : [base, base + 2, base + 1]
            }
        }
    }

    // Two strips share the same irregular shoreline. A narrow crest sits on the leading edge.
    static let surf = Solid(foam: false)
    static let froth = Solid(foam: true)

    private init(foam: Bool) {
        for arc in 0..<5 {
            let start = points.count
            for i in 0...28 {
                let u = Float(i) / 28
                let a = 0.09 + Float(arc) * 0.6 + u * 0.53
                let swell = max(0, sin(.pi * u))
                let r = 2.69 + 0.08 * cos(a * 9) + 0.031 * sin(a * 26)
                let width = swell * (0.14 + 0.03 * sin(a * 17))
                let height = swell * 0.078
                for j in 0...2 {
                    let d = Float(j) / 2
                    let x = foam ? r + width * (d * 0.65 - 0.38) : r + width * (d * 2 - 0.47)
                    let y = foam ? height * (1.06 + 0.13 * sin(d * .pi)) : height * (1 - d * d)
                    points.append(([x * cos(a), y, 0.91 * x * sin(a)], [0, 1, 0]))
                }
            }
            // Advance along the arc before moving outwards to face the sky.
            for i in 0..<28 {
                for j in 0..<2 {
                    let a = UInt32(start + 3 * i + j)
                    indices += [a, a + 3, a + 1, a + 1, a + 3, a + 4]
                }
            }
        }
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
    private var snowBursts: [Entity] = []
    #if targetEnvironment(simulator) || GARDEN_DEVICE_TEST
    var looseSnowCount: Int {
        snowBursts.reduce(0) { count, burst in
            count + (burst.isEnabled ? burst.children.count(where: { $0.isEnabled }) : 0)
        }
    }
    #endif
    private var drops: [Entity] = []
    private var accents: [Entity] = []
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
    func frameFilm(target: SIMD3<Float>, distance: Float, elevation: Float, azimuth: Float) {
        island.orientation = simd_quatf(angle: azimuth, axis: [0, 1, 0])
        let focus = island.orientation.act(target)
        let eye = focus + SIMD3<Float>(0, sin(elevation), cos(elevation)) * distance
        camera.look(at: focus, from: eye, relativeTo: world)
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
        guard let hit = hitTest(point, query: .nearest).first else { return nil }
        react(to: hit.entity)
        if tick != nil, !snowBursts.isEmpty { shakeOffSnow(at: hit.position) }
        return hit.entity.name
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
            // Restore the ambient pose beneath any interrupted flight or leap.
            motions.forEach { $0(time) }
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
        if land?.space == .coastal {
            if let tower = objects["Lighthouse"] { react(to: tower) }
            return
        }
        if land?.space == .wilderness {
            if let fire = objects["Campfire"] { react(to: fire) }
            return
        }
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
        box: Bool = false, tilt: Float = 0, unlit: Bool = false, shape: Solid? = nil
    ) {
        let placement = Placement(
            solid: shape ?? .fitting(size, box: box), color: color, position: p, size: size,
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
        // Tending and check-ins only change the number of flowers or lights.
        // Keep the scene, its gestures and any in-progress reactions intact.
        if land?.space != l.space {
            yaw = -0.18
            zoom = 1
        }
        var previous = land
        previous?.enrichment = l.enrichment
        land = l
        if previous == l {
            for (i, flower) in accents.enumerated() { flower.isEnabled = i < l.enrichment }
            return
        }
        stopReactions()
        reactions.removeAll()
        island.children.removeAll()
        weather.children.removeAll()
        motions.removeAll()
        objects.removeAll()
        snowBursts.removeAll()
        drops.removeAll()
        accents.removeAll()
        showerStart = nil
        palette.removeAll(keepingCapacity: true)
        if l.space == .coastal {
            coast(l)
        } else if l.space == .wilderness {
            retreat(l)
        } else {
            garden(l)
        }
        atmosphere(l)
        if l.snowy && l.holiday == .christmas { prepareSnowBursts() }
        mergeParts()
        // Place animated objects separately even if Reduce Motion keeps the display link off.
        motions.forEach { $0(time) }
        compose()
    }

    private func garden(_ l: Landscape) {
        let snowy = l.snowy
        light.light.color = snowy ? UIColor(rgb: 0xEFF6FF) : UIColor(red: 1, green: 0.90, blue: 0.78, alpha: 1)
        light.light.intensity = l.night ? 480 : 1650
        environment.lighting.intensityExponent = l.night ? -1.35 : -0.18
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
        grow(l, bed: bed)
        gardenFurniture(l.scenery.furniture)
    }

    private func flower(_ e: Entity, _ p: Point3, _ c: Int, full: Bool = false) {
        part(e, 0x46863E, p + [0, 0.17, 0], [0.049, 0.46, 0.049], box: true)
        part(e, 0x70B838, p + [0.09, 0.21, 0], [0.27, 0.12, 0.12], tilt: 0.64)
        if land?.scenery.flowers == .lavender && c != 0xFD4162 {
            for i in 0..<4 {
                let w = 0.135 - 0.017 * Float(i)
                part(e, c, p + [0, 0.38 + Float(i) * 0.075, 0], [w, 0.115, w], shape: .stone)
            }
        } else if full {
            for j in 0..<5 {
                let a = Float(j) * 1.2566
                part(e, c, p + [0.107 * cos(a), 0.42 + 0.095 * sin(a), -0.038 * sin(a)], [0.16, 0.16, 0.135])
            }
            part(e, land?.scenery.flowers == .sun ? 0x733825 : 0xFFC134, p + [0, 0.42, 0.09], [0.147, 0.14, 0.14])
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
        let colors: [Int] = switch l.scenery.flowers {
        case .mixed: [0xFF5E73, 0xFECE38, 0xFFF8EC, 0xBB76F9]
        case .sun: [0xFFAD22, 0xFFDD45, 0xFFCA14, 0xFFE673]
        case .lavender: [0xB589EE, 0x8257C8, 0xCFABFF, 0x986CEF]
        }
        if s == 1 {
            for a: Float in [-1, 1] {
                part(bed, 0x4BB13B, [a * 0.15, 0.39, 0], [0.47, 0.21, 0.17], tilt: a * 0.71)
            }
        }
        if s >= 2 { flower(bed, [0, 0.18, 0], l.scenery.flowers == .mixed ? 0xFFFAF1 : colors[1], full: true) }
        if s >= 3 {
            for i in 0..<(s >= 8 ? 32 : s >= 4 ? 12 : 4) {
                let a = Float(i) * 2.4
                var x = 1.55 + 0.85 * cos(a) * cos(a * 0.71)
                if i % 2 == 0 { x = -x }
                if x > 0 && s >= 7 { x *= -1 }
                let z = 1.02 + 0.95 * sin(a)
                if l.scenery.furniture != .none && abs(x + 1.35) < 0.76 && abs(z - 1.41) < 0.62 { continue }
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
            accents.append(flower)
        }
        precipitation(l)
    }

    private func precipitation(_ l: Landscape) {
        if l.snowy {
            snowfall()
        } else if l.drizzle {
            for i in 0..<21 {
                let a = Float(i) * 2.4
                let rain = piece(island, 0xCBF8FF, [3.1 * cos(a), 2, 2.95 * sin(a)], [0.029, 0.18, 0.027])
                motions.append { t in rain.position.y = 3.4 - (a + t * 2).truncatingRemainder(dividingBy: 3.4) }
            }
        }
    }

    // Three quick taps can overlap. Reuse the oldest burst on the next tap.
    private func prepareSnowBursts() {
        for _ in 0..<3 {
            let burst = Entity()
            burst.isEnabled = false
            for _ in 0..<8 { _ = piece(burst, 0xF5FBFF, .zero, .init(repeating: 0.08)) }
            island.addChild(burst)
            snowBursts.append(burst)
        }
    }

    private func shakeOffSnow(at point: Point3) {
        let burst = snowBursts.removeFirst()
        snowBursts.append(burst)
        // Start just clear of the tapped surface. Once loose, the snow turns with
        // the island but doesn't follow a bouncing animal or a swaying branch.
        let origin = point + simd_normalize(camera.position - point) * 0.22 + [0, 0.09, 0]
        burst.setPosition(origin, relativeTo: world)
        burst.orientation = island.orientation.inverse
        let drop = min(1.6, max(0.12, origin.y - 0.1))
        let flakes = burst.children.enumerated().map { i, flake in
            let side: Float = i.isMultiple(of: 2) ? -1 : 1
            let speed = side * (Float.random(in: 0.92...1.12) - 0.24 * Float(i / 2))
            let lift = Float.random(in: 0.82...1.68)
            let diameter = Float.random(in: 0.065...0.12)
            // End each arc at the ground, or dissolve earlier on tall objects.
            let lifetime = (lift + sqrt(lift * lift + 12 * drop)) / 6
            return (flake, speed, lift, diameter, lifetime)
        }
        let duration: Float = 1.2
        let reaction = Reaction(duration: duration) { p in
            burst.isEnabled = p < 1
            guard p < 1 else { return }
            for (i, item) in flakes.enumerated() {
                let (flake, speed, lift, diameter, lifetime) = item
                let t = p * duration - Float(i) * 0.014
                flake.isEnabled = t >= 0 && t < lifetime
                guard flake.isEnabled else { continue }
                let drift = 0.05 * sin(8 * t + Float(i))
                flake.position = [speed * (0.21 + t) + drift, (lift - 3 * t) * t, 0.46 * t]
                flake.scale = .init(repeating: diameter * min(1, (lifetime - t) * 5))
            }
        }
        reaction.update(0)
        playing[burst] = (time, reaction)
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
        part(home, land?.scenery.paint.color ?? 0xFAD79B, [0, 0.76, 0], [2.27, 1.52, 1.74], box: true)
        part(home, land?.scenery.paint.color ?? 0xFFDFAB, [0, 1.39, 0], [1.57, 1.57, 1.67], box: true, tilt: .pi / 4)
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

// MARK: - Wilderness

private extension Diorama {
    /// A smooth pulse that returns exactly to rest, including on interruption.
    func onTap(_ target: Entity, duration: Float, pose: @escaping (Float, Float) -> Void) {
        reactions[target] = { _ in
            Reaction(duration: duration) { p in
                pose(p, max(0, sin(.pi * p)))
            }
        }
    }

    /// Stagger small unlit details along a path without adding idle frame work.
    func trail(_ target: Entity, color: Int, count: Int, size: Point3, duration: Float,
               path: @escaping (Float, Float) -> Point3) {
        let dots = (0..<count).map { _ in
            let dot = piece(target, color, .zero, size)
            dot.model?.materials = [UnlitMaterial(color: .init(rgb: color))]
            dot.isEnabled = false
            return dot
        }
        reactions[target] = { _ in
            Reaction(duration: duration) { p in
                for (i, dot) in dots.enumerated() {
                    let index = Float(i) / Float(count - 1)
                    let t = (p - 0.45 * index) / 0.55
                    dot.isEnabled = t > 0 && t < 1
                    if dot.isEnabled {
                        dot.position = path(index, t)
                        dot.scale = size * sin(.pi * t)
                    }
                }
            }
        }
    }

    func retreat(_ land: Landscape) {
        let snow = land.snowy
        light.light.color = UIColor(rgb: land.night ? 0xBCD9FF : 0xFFEBCE)
        light.light.intensity = land.night ? 680 : 1580
        environment.lighting.intensityExponent = land.night ? -1.12 : -0.25

        // Lake, glacial rock and a wooded peninsula. The water stays below the dock.
        part(island, 0x384453, [0, -0.53, 0], [6.38, 1.14, 5.89])
        part(island, 0x52616B, [0, -0.39, 0], [6.62, 0.81, 6.07])
        let lake = group("Alpine lake", [1.81, -0.03, 0.59], [2.12, 0.16, 3.1])
        trail(lake, color: 0xD1FFFF, count: 9, size: [0.29, 0.034, 0.073], duration: 1.7) { i, t in
            [0.22 + 0.18 * sin(15 * i), 0.12 - 0.08 * i, -0.6 + i + t * 0.44]
        }
        part(lake, 0x358791, [-0.8, -0.14, -0.22], [4.46, 0.49, 4.82])
        part(island, 0x87755B, [-0.81, -0.18, -0.14], [4.9, 0.69, 5.85])
        let shore = [0xD4E4EE, 0x809765, 0x718359, 0xAE7B49][land.season]
        part(island, shore, [-0.83, -0.085, -0.12], [4.86, 0.63, 5.76])
        for i in 0..<34 {
            let a = Float(i) * 2 * .pi / 34
            let size = 0.3 + 0.23 * abs(sin(a * 6.37))
            let p: Point3 = [3.05 * cos(a), -0.175 + 0.043 * sin(a * 9), 2.79 * sin(a)]
            part(island, i % 2 == 0 ? 0x657580 : 0x778084, p, [size * 1.38, size, size * 1.18], shape: .stone)
            if snow { part(island, 0xF0F7FF, p + [0, size * 0.36, 0], [size * 1.26, 0.15, size * 1.1], shape: .stone) }
        }
        for i in 0..<9 {
            let p: Point3 = [1.55 + 0.51 * sin(Float(i) * 4), 0.09, Float(i) * 0.26 - 0.33]
            part(island, 0x83C0C5, p, [0.16 + 0.09 * Float(i % 3), 0.015, 0.05], shape: .stone)
        }
        let peaks = group("Ridgeline", [0, 0, -1.79], [3.6, 2.3, 1.09])
        trail(peaks, color: 0xFEF6DC, count: 8, size: [0.36, 0.14, 0.14], duration: 2.4) { i, t in
            [-1.8 + 2.8 * i + t, 2.43 + 0.15 * sin(i * 9), 0.56]
        }
        for (x, z, h, w) in [(-1.35, 0.19, 2.24, 2.6), (-0.38, 0, 2.69, 3.2),
                             (1.76, 0.71, 1.88, 2.6), (0.87, 0.08, 3.03, 2.89)] as [(Float, Float, Float, Float)] {
            let depth = w * 0.72
            part(peaks, x > 0 ? 0x667889 : 0x7D8E98, [x, h/2 - 0.09, z], [w, h, depth], shape: .peak)
            let cap: Float = snow ? 0.46 : 0.25
            part(peaks, 0xEBF4FF, [x, h * (1 - cap/2) - 0.08, z],
                 [w * cap * 1.035, h * cap, depth * cap * 1.035], shape: .peak)
        }

        for (x, z, h) in [(-2.43,-0.62,1.8), (-1.93,-0.96,2.36), (-2.63,0.15,1.4),
                          (0.37,-1.09,1.54), (1.33,-0.98,1.17), (2.29,-0.77,1.48),
                          (2.64,-0.23,0.93)] as [(Float,Float,Float)] {
            pine("Pine forest", [x, 0.03, z], height: h, snow: snow)
        }
        if land.stage >= 1 {
            for i in 0..<5 {
                part(island, 0x968674, [-0.67 - Float(i) * 0.17, 0.19, 0.66 + Float(i) * 0.33],
                     [0.29, 0.09, 0.22], shape: .stone)
            }
        }
        if land.stage >= 2 { pine("Pine sapling", [-2.37, 0.11, 1.01], height: 0.92, snow: snow) }
        if land.stage >= 11 {
            for i in 0..<4 {
                pine("Pine forest", [-1.9 + Float(i) * 1.17, 0, -1.72], height: 1.46, snow: snow)
            }
        }
        for (i, id) in land.plots.prefix(6).enumerated() {
            let a = 0.58 + Float(i) * 0.39
            pine(id, [2.51 * cos(a), 0.04, 2.37 * sin(a)], height: 0.67, snow: snow)
        }
        cabin(land, snow: snow)
        campfire()
        waterfront(land.stage)
        animals(land.stage)
        if land.stage >= 12 { lookout() }
        if land.stage >= 13 && land.night {
            // One merged ribbon of light behind the peaks, fading into the night sky.
            let shades = [0x19384B, 0x205B62, 0x348771, 0x3D967F, 0x348576, 0x29706C,
                          0x225D62, 0x1E4F5B, 0x1C4253, 0x19394C, 0x173245, 0x162E42]
            for i in -90...90 {
                let x = Float(i) * 0.058
                let y = 1.58 + 0.23 * sin(x * 2) + 0.12 * cos(x * 3)
                let h = 0.083 + 0.024 * sin(x * 1.3) + 0.009 * cos(x * 21)
                for (j, color) in shades.enumerated() {
                    part(weather, color, [x, y + Float(j) * h, -3.4],
                         [0.059, h * 1.02, 1], unlit: true, shape: .curtain)
                }
            }
        }
        if land.stage >= 14 {
            part(island, 0xFFCE71, [0.87, 3.04, -1.71], [0.095, 0.32, 0.095], unlit: true)
        }
        for (i, id) in land.ornaments.prefix(10).enumerated() {
            if id.hasPrefix("Memorial") {
                pine(id, [0.59, 0.16, -0.25], height: 1.3, snow: snow)
                continue
            }
            let a = 0.48 + Float(i) * 0.25
            let marker = group(id, [2.89 * cos(a), 0, 2.65 * sin(a)], [0.42, 0.43, 0.38])
            if id.hasPrefix("Rose") {
                onTap(marker, duration: 0.92) { p, lift in
                    marker.orientation = simd_quatf(angle: lift * 0.23 * sin(4 * .pi * p), axis: [0, 0, 1])
                }
                for j in 0..<3 {
                    let width = 0.35 - Float(j) * 0.065
                    part(marker, [0x59606B, 0x9D9384, 0xE3CFB2][j], [0, 0.07 + 0.12 * Float(j), 0],
                         [width, 0.16, width], shape: .stone)
                }
            } else {
                trail(marker, color: 0xFFE99C, count: 4, size: .init(repeating: 0.09), duration: 1.4) { i, t in
                    [0.18 * sin(i * 8), 0.46 + t * 0.45, 0.15]
                }
                part(marker, 0x69472F, [0, 0.24, 0], [0.06, 0.47, 0.06], shape: .board)
                part(marker, 0xFFD988, [0, 0.44, 0], [0.15, 0.19, 0.15], unlit: true, shape: .board)
                part(marker, 0x354457, [0, 0.58, 0], [0.32, 0.16, 0.32], shape: .peak)
            }
        }
        // The same capped enrichment counter adds warm lights around the shore.
        for i in 0..<12 {
            let a = Float(i) * 0.24 + 0.22
            let light = piece(island, 0xFFCB6E, [2.94 * cos(a), 0.14, 2.75 * sin(a)], .init(repeating: 0.086))
            light.model?.materials = [UnlitMaterial(color: .init(rgb: 0xFFCB6E))]
            light.isEnabled = i < land.enrichment
            accents.append(light)
        }
        precipitation(land)
    }

    func pine(_ name: String, _ position: Point3, height h: Float, snow: Bool) {
        let tree = group(name, position, [h * 0.39, h, h * 0.39])
        onTap(tree, duration: 1.4) { p, lift in
            tree.orientation = simd_quatf(angle: 0.16 * lift * sin(4 * .pi * p), axis: [0, 0, 1])
        }
        part(tree, 0x664733, [0, h * 0.2, 0], [h * 0.08, h * 0.4, h * 0.08], shape: .board)
        for i in 0..<3 {
            let w = h * (0.56 - 0.09 * Float(i))
            let y = h * (0.42 + 0.175 * Float(i))
            part(tree, [0x163E37, 0x21554A, 0x347161][i], [0, y, 0], [w, h * 0.47, w], shape: .peak)
            if snow {
                part(tree, 0xD7EBF5, [0, y + h * 0.061, 0], [w * 0.83, h * 0.38, w * 0.83], shape: .peak)
            }
        }
        motions.append { t in
            tree.orientation = simd_quatf(angle: 0.019 * sin(t * 1.5 + position.x), axis: [0,0,1])
        }
    }

    func cabin(_ land: Landscape, snow: Bool) {
        let house = group("Lakeside cabin", [-0.66, 0.19, -0.29], [1.86, 1.78, 1.45])
        trail(house, color: 0xFFDC85, count: 5, size: [0.09, 0.1, 0.09], duration: 1.9) { i, t in
            [0.43 * sin(8 * i + t), 0.5 + t, 1.04 + 0.25 * t]
        }
        let wood = 0x9C5A34, frame = 0x503225
        let glass = land.night ? 0xFFCA70 : 0x9AC4C7
        part(house, frame, [0, 0.03, 0.11], [2.03, 0.16, 1.74], shape: .board)
        for i in 0..<14 {
            let width: Float = i < 8 ? 1.85 : 1.8 - 0.24 * Float(i - 7)
            part(house, i.isMultiple(of: 2) ? wood : 0xB67142, [0, 0.16 + Float(i) * 0.122, 0],
                 [width, 0.128, 1.34], shape: .board)
        }
        for sign: Float in [-1, 1] {
            let tilt = -sign * 0.82
            part(house, 0x263947, [0.53 * sign, 1.38, 0], [1.62, 0.14, 1.78], tilt: tilt, shape: .board)
            part(house, frame, [0.53 * sign, 1.38, 0.9], [1.62, 0.121, 0.09], tilt: tilt, shape: .board)
            if snow {
                part(house, 0xECF6FF, [0.53 * sign, 1.48, 0], [1.62, 0.1, 1.78], tilt: tilt, shape: .board)
            }
            let x = sign * 0.56
            part(house, frame, [x, 0.61, 0.696], [0.46, 0.49, 0.066], shape: .board)
            for col: Float in [-1, 1] {
                for row: Float in [-1, 1] {
                    part(house, glass, [x + 0.094 * col, 0.61 + 0.1 * row, 0.736],
                         [0.159, 0.175, 0.03], unlit: true, shape: .board)
                }
            }
            part(house, glass, [0.928 * sign, 0.61, 0], [0.032, 0.4, 0.53], unlit: true, shape: .board)
        }
        part(house, frame, [0, 0.49, 0.71], [0.43, 0.8, 0.08], shape: .board)
        part(house, glass, [0, 1.28, 0.68], [0.38, 0.31, 0.03], unlit: true, shape: .board)
        part(house, 0xFFB74D, [0.12, 0.44, 0.77], .init(repeating: 0.062), unlit: true)
        if land.stage >= 3 {
            for i in 0..<5 {
                part(house, i % 2 == 0 ? 0x875536 : 0xCD9458, [1.11, 0.16 + 0.117 * Float(i), 0.2],
                     [0.37, 0.125, 0.61], shape: .board)
            }
        }
        if land.stage >= 4 {
            part(house, 0xFFF098, [-0.3, 0.88, 0.8], [0.117, 0.19, 0.12], unlit: true, shape: .board)
        }
        if land.stage >= 9 {
            part(house, 0x555560, [-0.55, 1.77, -0.25], [0.26, 0.97, 0.29], shape: .board)
            part(house, 0x333743, [-0.55, 2.26, -0.25], [0.33, 0.09, 0.35], shape: .board)
            for x: Float in [-0.86, 0.86] {
                part(house, frame, [x, 0.6, 0.9], [0.08, 1.02, 0.08], shape: .board)
            }
            part(house, 0x714021, [0, 0.095, 1.04], [1.97, 0.1, 0.34], shape: .board)
        }
    }

    func campfire() {
        let fire = group("Campfire", [-0.47, 0.19, 1.61], [0.92, 0.89, 0.86])
        for i in 0..<10 {
            let a = Float(i) * 0.628
            part(fire, i % 2 == 0 ? 0x5E5C59 : 0x81786C, [0.41 * cos(a), 0.033, 0.38 * sin(a)],
                 [0.26, 0.22, 0.26], shape: .stone)
        }
        for side: Float in [-1, 1] {
            part(fire, 0x62391F, [0, 0.115, side * 0.11], [0.66, 0.14, 0.16], tilt: side * 0.32, shape: .board)
        }
        let flame = Entity()
        fire.addChild(flame)
        for i in 0..<5 {
            let a = Float(i) * 1.257
            part(flame, 0xFF7023, [0.116 * cos(a), 0.36, 0.095 * sin(a)],
                 [0.3, 0.54 + 0.19 * sin(a), 0.27], tilt: 0.27 * cos(a), unlit: true, shape: .peak)
        }
        part(flame, 0xFFE68A, [0, 0.34, 0.21], [0.32, 0.4, 0.19], unlit: true, shape: .peak)
        motions.append { t in
            flame.scale.y = 1 + 0.08 * sin(t * 8) + 0.04 * sin(t * 13)
            flame.orientation = simd_quatf(angle: t * 0.8, axis: [0,1,0])
        }
        for i in 0..<4 {
            let puff = piece(fire, 0xACB7BB, .zero, .init(repeating: 0.1))
            motions.append { t in
                let u = (t * 0.36 + Float(i) / 4).truncatingRemainder(dividingBy: 1)
                puff.position = [0.47 * u + 0.058 * sin(t * 2 + u * 7), 0.73 + u * 0.96, 0]
                puff.scale = .init(repeating: 0.12 * sin(.pi * u))
            }
        }
        reactions[fire] = { _ in
            Reaction(duration: 1.35) { p in
                let lift = max(0, sin(.pi * p))
                fire.scale = [1 + 0.09 * lift, 1 + 0.69 * lift, 1 + 0.09 * lift]
            }
        }
    }

    func waterfront(_ stage: Int) {
        guard stage >= 6 else { return }
        let dock = group("Fishing dock", [1.45, 0.08, 0.49], [1.56, 0.33, 0.72])
        trail(dock, color: 0x9BD6DD, count: 5, size: [0.085, 0.14, 0.08], duration: 1.3) { i, t in
            [0.83 + 0.28 * t, 0.38 * sin(t * .pi), i * 0.5 - 0.25]
        }
        for i in 0..<9 {
            part(dock, i % 2 == 0 ? 0xAE7546 : 0xCF9159, [Float(i - 4) * 0.173, 0.14, 0],
                 [0.16, 0.085, 0.66], shape: .board)
        }
        for x: Float in [-0.42, 0.64] {
            for z: Float in [-0.31, 0.31] {
                part(dock, 0x645240, [x, 0.12, z], [0.1, 0.5, 0.1], shape: .board)
            }
        }
        if stage >= 8 {
            let boat = group("Canoe", [1.81, 0.12, 1.1], [1.29, 0.19, 0.39])
            onTap(boat, duration: 1.6) { p, lift in
                boat.position.x = 1.81 + 0.24 * lift
                boat.orientation = simd_quatf(angle: 0.17 * sin(4 * .pi * p) * lift, axis: [1, 0, 0])
            }
            part(boat, 0xBF4F25, [0, 0.027, 0], [1.34, 0.24, 0.44])
            part(boat, 0x442F26, [0, 0.122, 0], [1.12, 0.08, 0.33])
            for x: Float in [-0.27, 0.27] {
                part(boat, 0xDFA661, [x, 0.17, 0], [0.12, 0.029, 0.32], shape: .board)
            }
            motions.append { t in boat.position.y = 0.12 + 0.027 * sin(t * 1.9) }
        }
    }

    func animals(_ stage: Int) {
        guard stage >= 5 else { return }
        let deer = group("Deer", [-1.84, 0.15, 1.19], [0.8, 1.25, 0.36])
        part(deer, 0xB5733E, [0, 0.49, 0], [0.67, 0.35, 0.29])
        part(deer, 0xBB8148, [0.28, 0.72, 0], [0.21, 0.54, 0.23], tilt: -0.42)
        part(deer, 0xC18A53, [0.42, 0.95, 0], [0.34, 0.24, 0.25])
        part(deer, 0x241C1B, [0.59, 0.94, 0], .init(repeating: 0.081))
        part(deer, 0xFFF1CE, [-0.32, 0.55, 0], [0.12, 0.14, 0.135])
        for s: Float in [-1, 1] {
            for x: Float in [-0.22, 0.21] {
                part(deer, 0x73412C, [x, 0.25, s * 0.082], [0.066, 0.47, 0.063], shape: .board)
            }
            part(deer, 0x221D18, [0.45, 0.98, s * 0.109], .init(repeating: 0.053))
            part(deer, 0xAA6536, [0.3, 1.03, s * 0.111], [0.092, 0.19, 0.07], tilt: 0.7)
            part(deer, 0x694428, [0.35, 1.18, s * 0.086], [0.041, 0.32, 0.04], tilt: 0.35, shape: .board)
            part(deer, 0x694428, [0.394, 1.23, s * 0.086], [0.037, 0.19, 0.04], tilt: -0.54, shape: .board)
        }
        reactions[deer] = { _ in
            Reaction(duration: 0.97) { p in
                deer.orientation = simd_quatf(angle: -0.73 * sin(p * .pi), axis: [0,1,0])
            }
        }
        if stage >= 7 {
            let eagle = group("Eagle", .zero, [0.87, 0.21, 0.34], parent: weather)
            onTap(eagle, duration: 1.5) { p, lift in
                eagle.orientation *= simd_quatf(angle: 0.74 * lift, axis: [0, 0, 1])
            }
            part(eagle, 0x372D2A, [0, 0.07, 0], [0.16, 0.16, 0.46])
            part(eagle, 0xFAFAE9, [0, 0.109, 0.17], .init(repeating: 0.16))
            part(eagle, 0xEDAE3B, [0, 0.096, 0.266], [0.089, 0.063, 0.11])
            for s: Float in [-1, 1] {
                part(eagle, 0x382C29, [s * 0.28, 0.122, 0], [0.56, 0.085, 0.22], tilt: s * 0.24)
            }
            motions.append { t in
                let a = t * 0.32
                eagle.position = [2.48 * cos(a), 2.58 + 0.17 * sin(a * 3), 1.16 * sin(a)]
                eagle.orientation = simd_quatf(angle: -a, axis: [0,1,0])
            }
        }
        if stage >= 10 {
            let bear = group("Black bear", [0.95, 0.11, -0.47], [0.93, 0.7, 0.53])
            let head = Entity()
            bear.addChild(head)
            head.position = [0.2, 0.45, 0]
            onTap(bear, duration: 1.8) { p, lift in
                let sniff = lift * (0.54 + 0.17 * sin(6 * .pi * p))
                head.orientation = simd_quatf(angle: sniff, axis: [0, 0, 1])
            }
            let fur = 0x392D2A
            part(bear, fur, [0, 0.4, 0], [0.75, 0.55, 0.46])
            part(head, fur, [0.13, 0.08, 0], [0.42, 0.41, 0.4])
            part(head, 0xB58965, [0.31, 0.01, 0], [0.21, 0.15, 0.21])
            for side: Float in [-1, 1] {
                part(head, fur, [0.06, 0.25, 0.13 * side], .init(repeating: 0.16))
                for x: Float in [-0.22, 0.21] {
                    part(bear, fur, [x, 0.18, side * 0.13], [0.186, 0.38, 0.19])
                }
            }
        }
    }

    func lookout() {
        let tower = group("Lookout tower", [2.03, 0.04, -0.77], [0.63, 1.89, 0.63])
        trail(tower, color: 0xFFF293, count: 7, size: .init(repeating: 0.14), duration: 1.6) { i, t in
            [0.37 * cos(i * 6.28), 1.55 + 0.09 * sin(t * .pi), 0.37 * sin(i * 6.28)]
        }
        for x: Float in [-0.2, 0.2] {
            for z: Float in [-0.2, 0.2] {
                part(tower, 0x63341D, [x, 0.68, z], [0.086, 1.42, 0.09], shape: .board)
            }
        }
        part(tower, 0x784C31, [0, 1.37, 0], [0.72, 0.17, 0.72], shape: .board)
        part(tower, 0xFFD38D, [0, 1.55, 0], [0.45, 0.24, 0.45], unlit: true, shape: .board)
        part(tower, 0x354359, [0, 1.85, 0], [1, 0.44, 1], shape: .peak)
    }
}

private extension Diorama {
    func coast(_ l: Landscape) {
        light.light.color = UIColor(rgb: l.night ? 0xB2D7FF : 0xFFF1DC)
        light.light.intensity = l.night ? 730 : 1680
        environment.lighting.intensityExponent = l.night ? -1.0 : -0.2
        part(island, 0x174563, [0, -0.63, 0], [6.67, 1.07, 6.12])
        part(island, 0x146982, [0, -0.47, 0], [6.85, 0.89, 6.26])
        part(island, 0x249FB0, [0, -0.31, 0], [6.9, 0.71, 6.32])
        part(island, 0x4DC9C2, [-0.45, -0.19, -0.12], [5.43, 0.53, 5.0])
        part(island, 0xFFDC95, [-0.58, -0.085, -0.36], [4.64, 0.58, 4.15])
        part(island, 0x8A7766, [-0.86, 0.09, -0.74], [3.57, 0.84, 2.82])
        for i in 0..<25 {
            let a = Float(i) * 2 * .pi / 25
            let h = 0.46 + 0.26 * cos(3 * a) + 0.08 * sin(11 * a)
            let p: Point3 = [-0.85 + 1.58 * cos(a), h * 0.35, -0.74 + 1.22 * sin(a)]
            part(
                island, [0x655B57, 0x8D7966, 0xAE9171][i % 3], p, [0.7, h, 0.54], tilt: 0.16 * sin(a), shape: .stone
            )
        }
        part(island, l.season == 3 ? 0xD8A254 : 0x97BD67, [-0.84, 0.38, -0.73], [3.26, 0.42, 2.57])
        for i in 0..<6 {
            let a = Float(i)
            part(
                island, 0xF7DAA1, [-0.96 + a * 0.086, 0.56 - a * a * 0.011, 0.02 + a * 0.132],
                [0.31, 0.075, 0.16], shape: .stone)
        }
        lighthouse()
        surf(l)
        let s = l.stage
        do {
            let pools = group("Tide pools", [0.67, 0.12, 0.78], [1.3, 0.28, 0.91])
            splash(in: pools)
            for i in 0..<(s >= 1 ? 2 : 1) {
                let p: Point3 = i == 0 ? [0, 0, 0] : [0.48, -0.035, 0.39]
                part(pools, 0x356B74, p, [0.93, 0.18, 0.74])
                part(pools, 0x61E1D4, p + [0, 0.065, 0], [0.81, 0.10, 0.6])
                for j in 0..<9 {
                    let a = Float(j) * 0.698
                    part(
                        pools, j % 2 == 0 ? 0x657887 : 0xA4907E,
                        p + [0.43 * cos(a), 0.04, 0.35 * sin(a)], [0.28, 0.22, 0.25], shape: .stone)
                }
            }
        }
        if s >= 3 {
            for i in 0..<9 {
                let p: Point3 = [-1.83 + Float(i % 3) * 0.12, 0.21, 0.4 + Float(i / 3) * 0.15]
                part(
                    island, i % 2 == 0 ? 0x588045 : 0x96AD43, p, [0.1, 0.52, 0.11], tilt: 0.55 * sin(Float(i)),
                    shape: .peak)
            }
        }
        if s >= 4 {
            let star = group("Starfish", [-0.33, 0.21, 1.03], [0.47, 0.2, 0.45])
            onTap(star, duration: 1.15) { p, lift in
                star.position.y = 0.21 + 0.18 * lift
                star.orientation = simd_quatf(angle: p == 1 ? 0 : .pi * 2 * p * p * (3 - 2 * p), axis: [0, 1, 0])
            }
            for i in 0..<5 {
                let a = Float(i) * 1.257
                part(star, 0xFB734F, [0.13 * cos(a), 0.045, 0.13 * sin(a)], [0.16, 0.085, 0.16], shape: .stone)
            }
            part(star, 0xFB824F, [0, 0.06, 0], [0.26, 0.11, 0.26])
        }
        if s >= 5 {
            let crab = group("Shore crab", [-1.31, 0.16, 0.99], [0.65, 0.32, 0.4])
            part(crab, 0xDC4F30, [0, 0.12, 0], [0.43, 0.24, 0.28])
            let claws = Entity()
            crab.addChild(claws)
            onTap(crab, duration: 0.98) { p, lift in
                claws.position.y = lift * (0.16 + 0.08 * sin(6 * .pi * p))
                crab.orientation = simd_quatf(angle: 0.21 * lift * sin(4 * .pi * p), axis: [0, 1, 0])
            }
            for side: Float in [-1, 1] {
                part(crab, 0x232E39, [side * 0.085, 0.235, 0.07], .init(repeating: 0.061))
                part(claws, 0xFF634A, [side * 0.24, 0.2, 0.11], [0.17, 0.17, 0.15])
                for j in -1...1 {
                    part(
                        crab, 0xD43B23, [side * 0.18, 0.08, Float(j) * 0.076], [0.2, 0.052, 0.044],
                        tilt: -side * 0.5, shape: .stone)
                }
            }
            motions.append { t in crab.position.x = -1.31 + 0.14 * sin(t * 1.2) }
        }
        if s >= 6 {
            let pier = group("Jetty", [1.53, 0.11, -0.38], [2.1, 0.4, 0.64])
            trail(pier, color: 0xE5FFFF, count: 10, size: [0.2, 0.06, 0.12], duration: 1.55) { i, t in
                [i * 1.86 - 0.93, -0.06 + 0.14 * sin(.pi * t), 0.39 + t * 0.26]
            }
            for i in 0..<11 {
                let x = Float(i - 5) * 0.19
                part(pier, i % 2 == 0 ? 0xC68A56 : 0xE5B57D, [x, 0.22, 0], [0.18, 0.083, 0.66], shape: .board)
                if i % 5 == 0 {
                    for z: Float in [-0.29, 0.29] {
                        part(pier, 0x674539, [x, 0.076, z], [0.086, 0.72, 0.086], shape: .drum)
                    }
                }
            }
        }
        if s >= 7 { sailboat(at: [2.28, 0, 0.79], scale: 1, color: 0xE15034) }
        if s >= 8 { seal() }
        if s >= 9 {
            let house = group("Keeper’s cottage", [0.11, 0.44, -0.91], [0.96, 0.85, 0.86])
            trail(house, color: 0xFFF7BC, count: 4, size: [0.19, 0.21, 0.04], duration: 1.8) { i, _ in
                [cos(i * 3 * .pi) * 0.25, 0.35, 0.414]
            }
            part(house, 0xFFE9C2, [0, 0.32, 0], [0.88, 0.64, 0.75], box: true)
            part(house, 0xA73E32, [0, 0.65, 0], [1.13, 0.62, 1.1], shape: .peak)
            part(house, 0x29445B, [0, 0.23, 0.383], [0.18, 0.46, 0.04], shape: .board)
            for x: Float in [-0.25, 0.25] {
                part(house, 0xFFD36F, [x, 0.35, 0.385], [0.18, 0.2, 0.04], unlit: true, shape: .board)
            }
        }
        if s >= 10 {
            for i in 0..<3 {
                let h = Float(i + 1) * 0.42
                part(
                    island, 0x556574, [1.2 + Float(i) * 0.37, h * 0.32, -1.7], [0.72, h, 0.78], tilt: -0.19,
                    shape: .stone)
            }
        }
        if s >= 11 {
            for i in 0..<4 {
                let buoy = piece(island, i % 2 == 0 ? 0xFF6637 : 0xFFECC7, [0, 0, 0], [0.119, 0.17, 0.119])
                buoy.position = [1.27 + 0.31 * Float(i), 0, 2.15 - 0.18 * Float(i)]
                motions.append { t in buoy.position.y = 0.01 + 0.046 * sin(t * 2 + Float(i)) }
            }
        }
        if s >= 12 {
            pine("Clifftop pines", [-2, 0.33, -0.87], height: 1.41, snow: false)
            pine("Clifftop pines", [-2.28, 0.24, -0.42], height: 0.88, snow: false)
        }
        if s >= 13 {
            sailboat(at: [0.37, 0, -2.43], scale: 0.62, color: 0xFFE061)
            sailboat(at: [-2.84, 0, 0.41], scale: 0.7, color: 0x60ABA1)
        }
        for i in 0..<12 {
            let a = Float(i) * 0.235 + 0.29
            let p: Point3 = [2.88 * cos(a), 0.05, 2.61 * sin(a)]
            let foam = piece(island, 0xF8F4D7, p, [0.158, 0.038, 0.077])
            foam.isEnabled = i < l.enrichment
            accents.append(foam)
            if s >= 14 {
                part(island, 0xFFC555, p + [0, 0.08, 0], .init(repeating: 0.093), unlit: true)
            }
        }
        for (i, id) in (l.plots + l.ornaments).enumerated() {
            let a = 0.21 + Float(i) * 0.175
            let p: Point3 = [2.19 * cos(a), 0.05, 1.83 * sin(a)]
            let marker = group(id, p, [0.28, 0.33, 0.28])
            onTap(marker, duration: 1.35) { p, lift in
                marker.position.y = 0.05 + lift * (0.1 + 0.08 * sin(5 * .pi * p))
                marker.orientation = simd_quatf(angle: 0.38 * lift * sin(4 * .pi * p), axis: [0, 0, 1])
            }
            part(marker, 0xFBEEBC, [0, 0.09, 0], [0.22, 0.26, 0.22], shape: .drum)
            part(marker, i < l.plots.count ? 0xE74E35 : 0x145876, [0, 0.19, 0], [0.23, 0.09, 0.23], shape: .drum)
        }
        precipitation(l)
    }

    func lighthouse() {
        let tower = group("Lighthouse", [-0.96, 0.49, -0.54], [1, 3.06, 1])
        let navy = 0x20384A
        for i in 0..<4 {
            let width = 1.05 * pow(Float(0.86), Float(i))
            part(
                tower, i % 2 == 0 ? 0xFFF4DB : 0xD94535, [0, 0.27 + Float(i) * 0.51, 0],
                [width, 0.52, width], shape: .course)
        }
        for i in 0..<3 {
            part(
                tower, navy, [0, 0.82 + Float(i) * 0.51, 0.417 - Float(i) * 0.056], [0.105, 0.207, 0.08], box: true)
        }
        part(tower, navy, [0, 0.311, 0.49], [0.275, 0.54, 0.135], box: true)
        part(tower, navy, [0, 2.09, 0], [1.07, 0.13, 1.07], shape: .drum)
        part(tower, navy, [0, 2.36, 0], [1.02, 0.035, 1.02], shape: .drum)
        for i in 0..<12 {
            let a = Float(i) * 0.524
            part(tower, navy, [0.49 * cos(a), 2.25, 0.49 * sin(a)], [0.026, 0.22, 0.026], shape: .board)
            if i % 2 == 0 {
                part(tower, navy, [0.295 * cos(a), 2.42, 0.295 * sin(a)], [0.046, 0.53, 0.046], shape: .board)
            }
        }
        let lamp = Entity()
        tower.addChild(lamp)
        lamp.position.y = 2.45
        part(lamp, 0xFFE38A, [0, 0, 0], [0.545, 0.45, 0.545], unlit: true, shape: .drum)
        part(tower, 0xBD3D31, [0, 2.84, 0], [0.91, 0.43, 0.91], shape: .peak)
        part(tower, navy, [0, 3.07, 0], .init(repeating: 0.116))
        let beam = Entity()
        lamp.addChild(beam)
        var glow = UnlitMaterial(color: UIColor(rgb: 0xFFF49E))
        glow.blending = .transparent(opacity: .init(floatLiteral: 0.31))
        for side: Float in [-1, 1] {
            let ray = ModelEntity(mesh: Solid.peak.mesh, materials: [glow])
            ray.orientation = simd_quatf(angle: side * .pi / 2, axis: [0, 0, 1])
            ray.position.x = side * 0.91
            ray.scale = [0.53, 1.82, 0.53]
            beam.addChild(ray)
        }
        motions.append { t in beam.orientation = simd_quatf(angle: t * 0.64, axis: [0, 1, 0]) }
        reactions[tower] = { _ in
            Reaction(duration: 2.2) { p in
                let glow = max(0, sin(.pi * p))
                beam.scale = .init(repeating: 1 + glow * 0.91)
                lamp.scale = .init(repeating: 1 + glow * 0.23)
            }
        }
    }

    func surf(_ land: Landscape) {
        // Each breaker is one merged crest, rolling up the curved beach and receding.
        for row in 0..<3 {
            let crest = Entity()
            island.addChild(crest)
            part(crest, 0x64D8D3, .zero, .one, shape: .surf)
            part(crest, 0xE2FFFF, .zero, .one, shape: .froth)
            crest.orientation = simd_quatf(angle: Float(row) * 0.14, axis: [0, 1, 0])
            let speed: Float = land.scenery.weather == .wind ? 0.26 : 0.152
            motions.append { t in
                let p = (t * speed + Float(row) / 3).truncatingRemainder(dividingBy: 1)
                let rise = sin(p * .pi)
                crest.scale = [1.075 - p * 0.33, max(0.001, rise), 1.075 - p * 0.33]
                crest.position.y = -0.21 + 0.225 * p + 0.089 * rise
            }
        }
    }

    func sailboat(at p: Point3, scale: Float, color: Int) {
        let boat = group("Sailboat", p, [0.71, 1.26, 0.63])
        let hull = Entity()
        boat.addChild(hull)
        onTap(boat, duration: 2) { p, lift in
            hull.orientation = simd_quatf(angle: 0.65 * lift, axis: [0, 1, 0])
            hull.position.x = scale * 0.32 * lift * sin(2 * .pi * p)
        }
        hull.scale = .init(repeating: scale)
        part(hull, color, [0, 0.13, 0], [0.92, 0.32, 0.41])
        part(hull, 0x643D2C, [0, 0.7, 0], [0.04, 1.2, 0.04], shape: .drum)
        part(hull, 0xFFF4D8, [-0.17, 0.79, 0], [0.45, 0.83, 0.14], tilt: -0.28, shape: .peak)
        part(hull, 0xFFD56B, [0.19, 0.66, 0], [0.35, 0.63, 0.12], tilt: 0.37, shape: .peak)
        motions.append { t in
            boat.position.y = 0.049 * sin(t * 1.53 + p.x)
            boat.orientation = simd_quatf(angle: 0.085 * sin(t * 1.53 + p.x), axis: [0, 0, 1])
        }
    }

    func seal() {
        let seal = group("Harbor seal", [-0.15, 0, 2.19], [0.85, 0.58, 0.53])
        onTap(seal, duration: 1.35) { p, lift in
            seal.position.y += 0.48 * lift
            seal.orientation = simd_quatf(angle: 0.8 * lift * cos(.pi * p), axis: [0, 0, 1])
        }
        part(seal, 0x526982, [0, 0.12, 0], [0.84, 0.45, 0.46])
        part(seal, 0x6D8499, [0.28, 0.34, 0], [0.4, 0.41, 0.39])
        part(seal, 0xCFD6CA, [0.31, 0.3, 0.17], [0.21, 0.15, 0.112])
        part(seal, 0x172D45, [0.31, 0.345, 0.22], .init(repeating: 0.054))
        for side: Float in [-1, 1] {
            part(seal, 0x172D45, [0.308 + side * 0.088, 0.392, 0.159], .init(repeating: 0.048))
            part(seal, 0x536A81, [-0.44, 0.19, side * 0.085], [0.22, 0.34, 0.085], tilt: 0.55)
        }
        motions.append { t in seal.position.y = 0.028 + 0.06 * sin(t * 1.31) }
    }
}

private extension Diorama {
    func atmosphere(_ l: Landscape) {
        let sky = l.scenery.sky
        let mist = l.scenery.weather == .fog
        let wind = l.scenery.weather == .wind
        let twilight = sky == .dusk || sky == .dawn
        let colors: [Int]
        if l.night {
            colors = mist ? [0x37485F, 0x698295, 0x294456] : [0x101D40, 0x375585, 0x152E4A]
        } else if mist {
            colors = [0x95ADBD, 0xE5EAE7, 0x90ABAE]
        } else if l.drizzle {
            colors = [0x567796, 0xB5D1DB, 0x86ABAE]
        } else if sky == .dawn {
            colors = [0x848FCF, 0xFFCBAC, 0xFFDDB4]
        } else if sky == .dusk {
            colors = [0x7567AD, 0xFF9879, 0xFFCE87]
        } else if l.snowy {
            colors = [0x709CC6, 0xD6EBF8, 0xAEC6DA]
        } else {
            colors = [0x55ADDF, 0xBFE9ED, 0x8DCDCE]
        }
        environment.background = .color(UIColor(rgb: colors[1]))
        if twilight && !l.drizzle && !mist {
            light.light.color = UIColor(rgb: sky == .dawn ? 0xFFD3AE : 0xFFBB89)
            light.light.intensity = 1250
        }
        skyGradient(colors)
        if !mist && !l.drizzle {
            let x: Float = sky == .dawn ? -2.71 : 2.71
            part(
                weather, l.night ? 0xFFF5D8 : 0xFFE7A2, [x, twilight ? 1.79 : 2.5, -2.18],
                .init(repeating: twilight ? 1.04 : 0.72), unlit: true)
        }
        if l.night {
            for i in 0..<58 {
                let a = Float(i) * 2.4
                let p: Point3 = [5.6 * cos(a), 0.33 + 2.61 * sin(a * 3.2), -4.5]
                part(weather, 0xFFF5DA, p, .init(repeating: i % 5 == 0 ? 0.061 : 0.034), unlit: true, shape: .stone)
            }
        }
        if (l.night || twilight) && l.space != .coastal && !l.drizzle {
            for i in 0..<7 {
                let a = Float(i) * 0.89
                let firefly = piece(island, 0xFFF889, [0, 0, 0], .init(repeating: 0.066))
                firefly.model?.materials = [UnlitMaterial(color: .init(rgb: 0xFFF586))]
                motions.append { t in
                    firefly.position = [
                        2.36 * cos(a + t * 0.12), 0.86 + 0.27 * sin(t + a), 1.84 * sin(a + t * 0.12),
                    ]
                    firefly.scale = .init(repeating: 0.05 + 0.031 * sin(a * 3 + t * 1.48))
                }
            }
        }
        if l.scenery.weather == .rainbow {
            for (i, color) in [0xFF8876, 0xFFBE68, 0xFFE58D, 0x82DEAE, 0x7CC3FF, 0xAB99EB].enumerated() {
                let r = 3.59 - Float(i) * 0.094
                for j in 0...48 {
                    let a = .pi * Float(j) / 48
                    part(
                        weather, color, [r * cos(a), r * sin(a) - 0.92, -3.55], [0.275, 0.108, 0.05],
                        tilt: a - .pi / 2, unlit: true, shape: .board)
                }
            }
        }
        if mist || wind || l.drizzle || twilight {
            for i in 0..<(mist ? 6 : 3) {
                let cloud = Entity()
                weather.addChild(cloud)
                let f = Float(i)
                let x: Float = (i % 2 == 0 ? -1 : 1) * (2.13 + 0.42 * f)
                cloud.position = [x, mist ? 0.13 * f : 1.79 + 0.41 * sin(f * 4), -3.4 + 0.44 * f]
                for j in -2...2 {
                    let k = Float(j)
                    let h: Float = mist ? 0.32 : (0.51 - 0.13 * abs(k))
                    part(
                        cloud, l.night ? 0x52688D : mist ? 0xD6E0E3 : twilight ? 0xFFD5B3 : 0xD9EAF2,
                        [0.34 * k, 0, 0], [mist ? 2.58 : 0.86, h, 0.36], unlit: true, shape: .stone)
                }
                motions.append { t in
                    cloud.position.x = x + (wind ? 1.67 : 0.52) * sin(t * (wind ? 0.34 : 0.12) + f)
                }
            }
        }
        if wind {
            for i in 0..<9 {
                let leaf = piece(
                    weather, l.space == .coastal ? 0xF1FFFF : 0xDBA353, [0, 0, 0], [0.19, 0.036, 0.083])
                let f = Float(i) * 1.63
                motions.append { t in
                    let x = (t * 1.4 + f).truncatingRemainder(dividingBy: 8) - 4
                    leaf.position = [x, 0.92 + 0.48 * sin(x + f), 1.65 * cos(f)]
                    leaf.orientation = simd_quatf(angle: t * 2 + f, axis: [0, 0, 1])
                }
            }
        }
        if l.space == .coastal {
            flock("Gulls", count: l.stage >= 2 && !l.night ? 3 : 1, white: true)
        } else if l.night {
            owl()
        } else if !l.drizzle && !l.snowy {
            flock(l.season == 3 ? "Geese" : "Swallows", count: l.season == 3 ? 3 : 2, white: false)
        }
    }

    // A camera-facing sky stays behind the island through rotation, zoom and resizing.
    func skyGradient(_ colors: [Int]) {
        camera.children.removeAll()
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 2, height: 256), format: format)
        let image = renderer.image { ctx in
            let stops = colors.map { UIColor(rgb: $0).cgColor } as CFArray
            if let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: stops, locations: [0, 0.39, 1])
            {
                ctx.cgContext.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: 256), options: [])
            }
        }
        guard let cg = image.cgImage,
            let texture = try? TextureResource(
                image: cg, options: .init(semantic: .color, compression: .none, mipmapsMode: .none))
        else { return }
        var material = UnlitMaterial(color: .white)
        material.color = .init(tint: .white, texture: .init(texture))
        let sky = ModelEntity(mesh: .generatePlane(width: 128, height: 27), materials: [material])
        sky.position.z = -40
        camera.addChild(sky)
    }

    func flock(_ name: String, count: Int, white: Bool) {
        for i in 0..<count {
            let bird = group(name, [0, 0, 0], [0.77, 0.24, 0.34], parent: weather)
            if white {
                onTap(bird, duration: 1.6) { p, lift in
                    bird.position.y -= 0.78 * lift
                    bird.orientation *= simd_quatf(angle: 0.7 * lift * cos(.pi * p), axis: [1, 0, 0])
                }
            }
            let color = white ? 0xFFF9E9 : 0x34485A
            part(bird, color, [0, 0, 0], [0.12, 0.12, 0.34], shape: .stone)
            part(bird, 0xED9B31, [0, 0.023, 0.18], [0.056, 0.044, 0.11], shape: .stone)
            let phase = Float(i) * 0.82
            for side: Float in [-1, 1] {
                let wing = Entity()
                bird.addChild(wing)
                part(wing, color, [side * 0.15, 0, 0], [0.35, 0.055, 0.158], shape: .stone)
                part(
                    wing, 0x344356, [side * 0.357, -0.045, -0.045], [0.21, 0.045, 0.11], tilt: -side * 0.47,
                    shape: .stone)
                motions.append { t in
                    wing.orientation = simd_quatf(
                        angle: side * (0.27 + 0.31 * sin(4 * t + phase)), axis: [0, 0, 1])
                }
            }
            motions.append { t in
                let a = t * 0.26 + phase + 0.58
                bird.position = [3.04 * cos(a), 2.46 + 0.21 * sin(t + phase), 1.24 * sin(a) - 1.52]
                bird.orientation = simd_quatf(angle: atan2(-3.04 * sin(a), 1.24 * cos(a)), axis: [0, 1, 0])
            }
        }
    }

    func owl() {
        let owl = group("Owl", [-1.01, 0.16, 2.15], [0.43, 0.57, 0.42])
        part(owl, 0x87563F, [0, 0.26, 0], [0.41, 0.54, 0.38], shape: .stone)
        part(owl, 0xFFCE83, [0, 0.2, 0.09], [0.28, 0.34, 0.23], shape: .stone)
        for side: Float in [-1, 1] {
            part(owl, 0x82513F, [0.12 * side, 0.49, 0], [0.17, 0.22, 0.19], tilt: -side * 0.29, shape: .peak)
            part(owl, 0xFFDF8F, [0.085 * side, 0.39, 0.148], .init(repeating: 0.17), unlit: true, shape: .stone)
            part(owl, 0x1E2636, [0.085 * side, 0.39, 0.213], .init(repeating: 0.08), shape: .stone)
        }
        motions.append { t in owl.orientation = simd_quatf(angle: 0.56 * sin(t * 0.88), axis: [0, 1, 0]) }
    }

    func gardenFurniture(_ style: Scenery.Furniture) {
        guard style != .none else { return }
        let bench = group(style.rawValue, [-1.35, 0.12, 1.41], [1.11, 0.75, 0.67])
        bench.orientation = simd_quatf(angle: 0.43, axis: [0, 1, 0])
        for side: Float in [-1, 1] {
            for z: Float in [-0.18, 0.18] {
                part(bench, 0x5A3B35, [side * 0.39, 0.17, z], [0.087, 0.43, 0.083], shape: .board)
            }
        }
        for i in 0..<3 {
            part(bench, 0xCC7948, [0, 0.37, Float(i - 1) * 0.18], [1.14, 0.09, 0.17], shape: .board)
        }
        if style == .bench {
            for side: Float in [-1, 1] {
                part(bench, 0x5A3B35, [side * 0.39, 0.53, -0.23], [0.087, 0.49, 0.083], shape: .board)
            }
            part(bench, 0xFFA971, [0, 0.66, -0.21], [1.14, 0.22, 0.085], shape: .board)
        } else {
            for side: Float in [-1, 1] {
                part(bench, 0x955233, [0, 0.2, side * 0.39], [1.15, 0.083, 0.177], shape: .board)
                part(bench, 0x5A3B35, [side * 0.39, 0.16, 0], [0.083, 0.072, 0.86], shape: .board)
            }
            part(bench, 0xF3C04A, [0, 0.51, 0], [0.18, 0.2, 0.18], shape: .drum)
        }
    }
}
