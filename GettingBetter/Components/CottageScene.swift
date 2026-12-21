import RealityKit
import SwiftUI

struct Landscape: Equatable {
    var stage = 0
    var years = 0
    var season = (Calendar.current.component(.month, from: Date()) % 12) / 3
    var night = !(7...18).contains(Calendar.current.component(.hour, from: Date()))
    var drizzle = Calendar.current.component(.day, from: Date()).isMultiple(of: 4)
    var plots: [String] = []
    var ornaments: [String] = []
    var enrichment = 0
}

struct CottageScene: UIViewRepresentable {
    var land: Landscape
    var water: Int = 0
    var quiet = false
    var paused = false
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
            suspended: hidden,
            frozen: frozen,
            motion: !hidden && phase == .active && !reduce && !quiet && !paused && !appLocked,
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

    // Stopping the animation timer alone leaves RealityKit rendering behind the sheet.
    // Keep the last frame visible around the sheet and reuse the live view on dismissal.
    func freeze(_ view: Diorama) {
        guard view.superview === self else { return }
        view.setMotion(false)
        if let snapshot = view.snapshotView(afterScreenUpdates: false) {
            snapshot.frame = bounds
            addSubview(snapshot)
            still = snapshot
        }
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
        for subview in subviews {
            if subview.frame != bounds {
                subview.frame = bounds
            }
            subview.setNeedsLayout()
            subview.layoutIfNeeded()
        }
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
            diorama.setSuspended(true)
            diorama.removeFromSuperview()
        }
    }

    private func apply(_ entry: HostEntry) {
        guard let container = entry.container else { return }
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
        view.setSuspended(state.suspended)
        if reparented || !state.suspended {
            view.setNeedsLayout()
            view.layoutIfNeeded()
            view.compose()
        }
        view.setMotion(state.motion)
        if !reparented, let last = view.water, last != state.water { view.shower() }
        view.water = state.water
    }
}

private typealias Point3 = SIMD3<Float>

@MainActor final class Diorama: ARView {
    private let world = AnchorEntity(world: .zero)
    private let island = Entity()
    private let camera = PerspectiveCamera()
    private let light = DirectionalLight()
    private let sphere = MeshResource.generateSphere(radius: 0.5)
    private let cube = MeshResource.generateBox(size: 1, cornerRadius: 0.13)
    private var materials: [Int: SimpleMaterial] = [:]
    private var yaw: Float = -0.18
    private var zoom: Float = 1
    private let rotationPan = UIPanGestureRecognizer()
    private var tick: CADisplayLink?
    private var lastTimestamp: CFTimeInterval?
    private var motions: [(Float) -> Void] = []
    private var time: Float = 0
    private var pulse: (Entity, Float)?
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
        for entity in [island, camera, light] { world.addChild(entity) }
        camera.camera.fieldOfViewInDegrees = 36
        light.light.color = UIColor(red: 1, green: 0.90, blue: 0.78, alpha: 1)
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

    override func layoutSubviews() {
        super.layoutSubviews()
        compose()
    }
    func compose() {
        guard bounds.width > 1, bounds.height > 1 else { return }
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
        yaw += Float(recognizer.translation(in: self).x) * 0.012
        recognizer.setTranslation(.zero, in: self)
        compose()
    }
    @objc private func pinch(_ recognizer: UIPinchGestureRecognizer) {
        guard recognizer.scale.isFinite, recognizer.scale > 0 else { return }
        zoom = min(2.6, max(0.8, zoom * Float(recognizer.scale)))
        recognizer.scale = 1
        compose()
    }
    @objc private func tap(_ recognizer: UITapGestureRecognizer) {
        guard let hit = entity(at: recognizer.location(in: self)) else { return }
        if tick != nil {
            pulse?.0.scale = .one
            pulse = (hit, time)
        }
        picked(hit.name)
    }

    func setSuspended(_ suspended: Bool) {
        let changed = world.isEnabled != !suspended || isHidden != suspended
        if !changed { return }
        world.isEnabled = !suspended
        isHidden = suspended
        if !suspended {
            setNeedsLayout()
            layoutIfNeeded()
            compose()
        }
    }

    func setMotion(_ enabled: Bool) {
        if !enabled {
            tick?.invalidate()
            tick = nil
            lastTimestamp = nil
            pulse?.0.scale = .one
            pulse = nil
            showerStart = nil
            drops.forEach { $0.isEnabled = false }
        } else if tick == nil && window != nil && !isHidden {
            let timer = CADisplayLink(target: self, selector: #selector(step))
            // Avoid capping ProMotion refresh hints below 60Hz while scrolling or pushing views.
            let target: Float = ProcessInfo.processInfo.isLowPowerModeEnabled ? 20 : 30
            timer.preferredFrameRateRange = CAFrameRateRange(minimum: 15, maximum: target, preferred: target)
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
        if let (entity, start) = pulse {
            let p = min(1, (time - start) * 1.7)
            entity.scale = .init(repeating: 1 + sin(p * .pi) * 0.18)
            if p >= 1 {
                entity.scale = .one
                pulse = nil
            }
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
        pulse?.0.scale = .one
        if let plant = objects["Seed"] { pulse = (plant, time) }
    }

    private func group(_ name: String, _ p: Point3, _ size: Point3) -> Entity {
        let e = Entity()
        e.position = p
        e.name = name
        e.components.set(
            CollisionComponent(shapes: [.generateBox(size: size).offsetBy(translation: [0, size.y / 2, 0])]))
        island.addChild(e)
        objects[name] = e
        return e
    }

    @discardableResult
    private func part(
        _ parent: Entity, _ color: Int, _ p: Point3, _ size: Point3,
        box: Bool = false, tilt: Float = 0
    ) -> ModelEntity {
        let material =
            materials[color] ?? SimpleMaterial(color: UIColor(rgb: color), roughness: 0.86, isMetallic: false)
        materials[color] = material
        let model = ModelEntity(mesh: box ? cube : sphere, materials: [material])
        model.position = p
        model.scale = size
        if tilt != 0 { model.orientation = simd_quatf(angle: tilt, axis: [0, 0, 1]) }
        parent.addChild(model)
        return model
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
        island.children.removeAll()
        motions.removeAll()
        objects.removeAll()
        drops.removeAll()
        accentFlowers.removeAll()
        pulse = nil
        showerStart = nil
        light.light.intensity = l.night ? 480 : 1650
        environment.lighting.intensityExponent = l.night ? -1.35 : -0.18
        environment.background = .color(UIColor(rgb: l.night ? 0x223659 : (l.drizzle ? 0xBFD9DA : 0xBCE7EF)))
        let grass = [0x9DBE96, 0xA5D960, 0x94CF55, 0xC7BE53][min(3, max(0, l.season))]
        part(island, 0x955638, [0, -0.52, 0], [6.1, 0.96, 5.6])
        part(island, 0xD09257, [0, -0.31, 0], [6.44, 0.64, 5.95])
        part(island, grass, [0, -0.13, 0], [6.52, 0.5, 6.08])
        for i in 0..<22 {
            let a = Float(i) * 0.2856
            part(island, i % 2 == 0 ? 0x669F56 : grass, [3 * cos(a), -0.14, 2.78 * sin(a)], [0.56, 0.36, 0.55])
        }
        for i in 0..<13 {
            let a = Float(i) * 0.24
            let x = cos(a) * 2.49
            let z = -sin(a) * 2.16
            part(island, i % 2 == 0 ? 0x559957 : 0x7BB74A, [x, 0.19, z], [0.85, 0.83, 0.84])
        }
        cottage()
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
            let drop = part(
                island, 0x87EFFF, [-0.29 + cos(a) * 0.54, 2, 1.36 + sin(a) * 0.48], [0.07, 0.16, 0.07])
            drop.isEnabled = false
            drops.append(drop)
        }
        for i in 0..<7 {
            let a = Float(i) * 0.85
            let dot = part(island, 0xFFF488, [2.2 * cos(a), 0.8, 1.98 * sin(a)], [0.065, 0.065, 0.065])
            dot.model?.materials = [UnlitMaterial(color: .init(rgb: 0xFFF586))]
            motions.append { t in dot.position.y = 0.78 + 0.32 * sin(t + a) }
        }
        grow(l, bed: bed)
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
        let tree = group(name, p, [1.25 * size, 2.1 * size, 1.25 * size])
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
    }

    private func wildlife(_ s: Int) {
        let bunny = group("Rabbit", [0.39, 0.09, 1.57], [0.6, 0.81, 0.55])
        part(bunny, 0xFFFAE6, [0, 0.21, 0], [0.43, 0.47, 0.43])
        part(bunny, 0xFFFAE6, [0, 0.43, 0.071], [0.48, 0.38, 0.4])
        for a: Float in [-1, 1] {
            part(bunny, 0xFFF6E1, [0.113 * a, 0.69, 0], [0.14, 0.41, 0.15], tilt: -a * 0.18)
            part(bunny, 0xF89691, [0.113 * a, 0.69, 0.052], [0.074, 0.34, 0.084], tilt: -a * 0.18)
            part(bunny, 0x412821, [0.096 * a, 0.46, 0.26], [0.056, 0.064, 0.05])
        }
        part(bunny, 0xFF888D, [0, 0.41, 0.28], [0.055, 0.04, 0.03])
        motions.append { t in bunny.position.y = 0.09 + 0.24 * max(0, sin(t * 2.3) - 0.46) }
        if s >= 4 {
            for i in 0..<3 {
                let bug = group("Butterflies", [-1.3, 1, 1.6], [0.4, 0.32, 0.4])
                for a: Float in [-1, 1] {
                    let wing = part(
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
        if s >= 7 {
            let bird = group("Bluebird", [-0.42, 2.34, -0.45], [0.51, 0.49, 0.42])
            part(bird, 0x3780C6, [0, 0.15, 0], [0.44, 0.39, 0.4])
            part(bird, 0x83DEF8, [0.092, 0.33, 0.07], [0.33, 0.32, 0.32])
            part(bird, 0xF78612, [0.28, 0.31, 0.14], [0.21, 0.09, 0.11])
            part(bird, 0x181628, [0.13, 0.36, 0.22], [0.06, 0.065, 0.06])
            motions.append { t in bird.position.y = 2.36 + 0.055 * sin(3 * t) }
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
            part(pond, 0xC4AD88, [0, -0.046, 0], [1.96, 0.2, 2.06])
            let pool = part(pond, 0x51CBDC, [0, 0.028, 0], [1.75, 0.165, 1.91])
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
                let glow = part(island, 0xFFBB55, p, [0.19, 0.24, 0.19])
                glow.model?.materials = [UnlitMaterial(color: UIColor(rgb: colors[(palette + i) % colors.count]))]
                part(island, 0x875328, p + [0, 0.13, 0], [0.18, 0.06, 0.18])
            }
            for i in 0...min(16, years - 20) {
                let a = Float(i) * 0.33
                part(
                    island, colors[(palette + i) % colors.count], [2.64 * cos(a), 0.54, -2.41 * sin(a)],
                    [0.27, 0.28, 0.27])
            }
        }
        wildlife(s)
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
            let flower = part(island, colors[i % 4], [2.84 * cos(a), 0.13, 2.65 * sin(a)], [0.18, 0.19, 0.16])
            flower.isEnabled = i < l.enrichment
            accentFlowers.append(flower)
        }
        if l.drizzle {
            for i in 0..<21 {
                let a = Float(i) * 2.4
                let rain = part(island, 0xCBF8FF, [3.1 * cos(a), 2, 2.95 * sin(a)], [0.029, 0.18, 0.027])
                motions.append { t in rain.position.y = 3.4 - (a + t * 2).truncatingRemainder(dividingBy: 3.4) }
            }
        }
    }

    private func cottage() {
        let home = group("Cottage", [0, 0.08, -0.69], [2.45, 2.48, 1.78])
        part(home, 0xFAD79B, [0, 0.76, 0], [2.27, 1.52, 1.74], box: true)
        part(home, 0xFFDFAB, [0, 1.39, 0], [1.57, 1.57, 1.67], box: true, tilt: .pi / 4)
        part(home, 0xA65340, [0.76, 2.01, -0.28], [0.4, 1.12, 0.45], box: true)
        part(home, 0x793C3A, [0.76, 2.59, -0.28], [0.55, 0.19, 0.59], box: true)
        for i in 0..<3 {
            let puff = part(home, 0xF7F4DF, [0.8, 2.83, -0.28], [0.19, 0.16, 0.17])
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
            let x = sign * 0.74
            part(home, 0x824438, [x, 0.83, 0.89], [0.52, 0.61, 0.11], box: true)
            window(home, [x, 0.84, 0.95], [0.39, 0.47, 0.065])
            part(home, 0x914733, [x, 0.48, 1], [0.67, 0.19, 0.29], box: true)
            for j in -1...1 {
                part(home, 0x508438, [x + 0.19 * Float(j), 0.63, 1.04], [0.26, 0.2, 0.27])
                part(home, j == 0 ? 0xFFF48C : 0xFF7294, [x + 0.19 * Float(j), 0.72, 1.11], [0.15, 0.15, 0.15])
            }
        }
        part(home, 0x77382A, [0, 0.57, 0.92], [0.76, 1.14, 0.13], box: true)
        part(home, 0x278879, [0, 0.55, 1], [0.61, 1.05, 0.1], box: true)
        part(home, 0xFFCA4F, [0.18, 0.53, 1.09], [0.1, 0.1, 0.1])
        part(home, 0xFFD9A6, [0, 0.06, 1.13], [0.92, 0.17, 0.52], box: true)
        part(home, 0x6B3836, [0, 1.66, 0.86], [0.55, 0.55, 0.14])
        window(home, [0, 1.66, 0.94], [0.42, 0.42, 0.09], round: true)
    }

    private func window(_ home: Entity, _ p: Point3, _ size: Point3, round: Bool = false) {
        let glass = part(home, 0xFFD469, p, size, box: !round)
        glass.model?.materials = [UnlitMaterial(color: UIColor(rgb: 0xFFDC73))]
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
