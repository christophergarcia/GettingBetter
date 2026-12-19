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
    var picked: (String) -> Void = { _ in }
    @Environment(\.accessibilityReduceMotion) private var reduce

    func makeUIView(context: Context) -> Diorama { Diorama(frame: .zero) }
    func updateUIView(_ view: Diorama, context: Context) {
        view.picked = picked
        if view.land != land { view.build(land) }
        view.setMotion(!reduce && !quiet)
        if let last = view.water, last != water { view.shower() }
        view.water = water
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
    private var tick: CADisplayLink?
    private var motions: [(Float) -> Void] = []
    private var time: Float = 0
    private var pulse: (Entity, Float)?
    private var drops: [Entity] = []
    private var showerStart: Float?
    private var objects: [String:Entity] = [:]
    private(set) var land: Landscape?
    var picked: (String) -> Void = { _ in }
    var water: Int?

    required init(frame: CGRect) {
        super.init(frame: frame, cameraMode: .nonAR, automaticallyConfigureSession: false)
        renderOptions = [.disableMotionBlur, .disableDepthOfField, .disableCameraGrain]
        scene.addAnchor(world)
        for entity in [island, camera, light] { world.addChild(entity) }
        camera.camera.fieldOfViewInDegrees = 36
        light.light.color = UIColor(red: 1, green: 0.90, blue: 0.78, alpha: 1)
        light.look(at: .zero, from: [-4,8,5], relativeTo: world)
        light.shadow = DirectionalLightComponent.Shadow(maximumDistance: 18, depthBias: 1)
        let pan = UIPanGestureRecognizer(target: self, action: #selector(drag))
        pan.maximumNumberOfTouches = 1
        addGestureRecognizer(pan)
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
    private func compose() {
        let ratio = Float(bounds.width / max(1, bounds.height))
        let d: Float = 11.4 / zoom * max(1, 0.87 / max(0.5, ratio))
        camera.look(at: [0,0.57,0], from: [0,0.57+d*0.49,d*0.872], relativeTo: world)
        island.orientation = simd_quatf(angle: yaw, axis: [0,1,0])
    }
    @objc private func drag(_ recognizer: UIPanGestureRecognizer) {
        yaw += Float(recognizer.translation(in: self).x) * 0.012
        recognizer.setTranslation(.zero, in: self)
        compose()
    }
    @objc private func pinch(_ recognizer: UIPinchGestureRecognizer) {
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

    func setMotion(_ enabled: Bool) {
        if !enabled {
            tick?.invalidate()
            tick = nil
            pulse?.0.scale = .one
            pulse = nil
            drops.forEach { $0.isEnabled = false }
        } else if tick == nil && window != nil {
            let timer = CADisplayLink(target: self, selector: #selector(step))
            timer.preferredFramesPerSecond = ProcessInfo.processInfo.isLowPowerModeEnabled ? 20 : 30
            timer.add(to: .main, forMode: .common)
            tick = timer
        }
        moving = enabled
    }
    private var moving = true
    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil { setMotion(moving) }
        else { tick?.invalidate(); tick = nil }
    }
    @objc private func step(_ timer: CADisplayLink) {
        time += Float(timer.targetTimestamp - timer.timestamp)
        motions.forEach { $0(time) }
        if let (entity, start) = pulse {
            let p = min(1, (time - start) * 1.7)
            entity.scale = .init(repeating: 1 + sin(p * .pi) * 0.18)
            if p >= 1 { entity.scale = .one; pulse = nil }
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
        if let plant = objects["Seed"] { pulse = (plant, time) }
    }

    private func group(_ name: String, _ p: Point3, _ size: Point3) -> Entity {
        let e = Entity()
        e.position = p
        e.name = name
        e.components.set(CollisionComponent(shapes: [.generateBox(size: size).offsetBy(translation: [0,size.y/2,0])]))
        island.addChild(e)
        objects[name] = e
        return e
    }

    @discardableResult
    private func part(_ parent: Entity, _ color: Int, _ p: Point3, _ size: Point3,
                      box: Bool = false, tilt: Float = 0) -> ModelEntity {
        if materials[color] == nil {
            materials[color] = SimpleMaterial(color: UIColor(rgb: color), roughness: 0.86, isMetallic: false)
        }
        let model = ModelEntity(mesh: box ? cube : sphere, materials: [materials[color]!])
        model.position = p
        model.scale = size
        if tilt != 0 { model.orientation = simd_quatf(angle: tilt, axis: [0,0,1]) }
        parent.addChild(model)
        return model
    }

    func build(_ l: Landscape) {
        land = l
        island.children.removeAll()
        motions.removeAll()
        objects.removeAll()
        drops.removeAll()
        pulse = nil
        light.light.intensity = l.night ? 480 : 1650
        environment.lighting.intensityExponent = l.night ? -1.35 : -0.18
        environment.background = .color(UIColor(rgb: l.night ? 0x223659 : (l.drizzle ? 0xBFD9DA : 0xBCE7EF)))
        let grass = [0x9DBE96,0xA5D960,0x94CF55,0xC7BE53][l.season]
        part(island,0x955638,[0,-0.52,0],[6.1,0.96,5.6])
        part(island,0xD09257,[0,-0.31,0],[6.44,0.64,5.95])
        part(island,grass,[0,-0.13,0],[6.52,0.5,6.08])
        for i in 0..<22 {
            let a = Float(i)*0.2856
            part(island,i%2 == 0 ? 0x669F56 : grass,[3*cos(a),-0.14,2.78*sin(a)],[0.56,0.36,0.55])
        }
        for i in 0..<13 {
            let a = Float(i)*0.24
            let x = cos(a)*2.49
            let z = -sin(a)*2.16
            part(island,i%2 == 0 ? 0x559957 : 0x7BB74A,[x,0.19,z],[0.85,0.83,0.84])
        }
        cottage()
        for i in 0..<9 {
            let x = Float(i)*0.45 - 1.8
            part(island,0xFFE1B2,[x,0.39,-1.88],[0.16,0.8,0.15],box:true)
        }
        part(island,0xF3C494,[0,0.48,-1.93],[3.9,0.13,0.1],box:true)
        let bed = group("Seed",[-0.29,0.1,1.36],[0.95,0.72,0.83])
        part(bed,0xAD6744,[0,0,0],[1.08,0.25,0.86])
        part(bed,0xFFE891,[0,0.15,0],[0.26,0.31,0.21],tilt:-0.32)
        for i in 0..<20 {
            let a = Float(i)*2.4
            let drop = part(island,0x87EFFF,[-0.29+cos(a)*0.54,2,1.36+sin(a)*0.48],[0.07,0.16,0.07])
            drop.isEnabled = false
            drops.append(drop)
        }
        for i in 0..<7 {
            let a = Float(i) * 0.85
            let dot = part(island,0xFFF488,[2.2*cos(a),0.8,1.98*sin(a)],[0.065,0.065,0.065])
            dot.model?.materials = [UnlitMaterial(color: .init(rgb: 0xFFF586))]
            motions.append { t in dot.position.y = 0.78 + 0.32*sin(t+a) }
        }
        compose()
    }

    private func cottage() {
        let home = group("Cottage",[0,0.08,-0.69],[2.45,2.48,1.78])
        part(home,0xFAD79B,[0,0.76,0],[2.27,1.52,1.74],box:true)
        part(home,0xFFDFAB,[0,1.39,0],[1.57,1.57,1.67],box:true,tilt:.pi/4)
        part(home,0xA65340,[0.76,2.01,-0.28],[0.4,1.12,0.45],box:true)
        part(home,0x793C3A,[0.76,2.59,-0.28],[0.55,0.19,0.59],box:true)
        for i in 0..<3 {
            let puff = part(home,0xF7F4DF,[0.8,2.83,-0.28],[0.19,0.16,0.17])
            motions.append { t in
                let v = (t*0.28+Float(i)/3).truncatingRemainder(dividingBy: 1)
                puff.position = [0.79+v*v*0.85,2.72+v*0.88,-0.28]
                puff.scale = .init(repeating: 0.29*sin(v * .pi))
            }
        }
        for sign: Float in [-1,1] {
            let angle = -sign * 0.71
            part(home,0x773C33,[sign*0.68,1.85,0],[1.97,0.19,2.24],box:true,tilt:angle)
            for row in 0..<4 {
                for col in 0..<6 {
                    let u = Float(row)
                    let color = [0xDB5340,0xF06B42,0xC8423A][(row + col*col)%3]
                    part(home,color,[sign*(0.23+0.35*u),2.39-0.30*u,Float(col)*0.36-0.9],
                         [0.62,0.19,0.423],box:true,tilt:angle)
                }
            }
            let x = sign * 0.74
            part(home,0x824438,[x,0.83,0.89],[0.52,0.61,0.11],box:true)
            window(home,[x,0.84,0.95],[0.39,0.47,0.065])
            part(home,0x914733,[x,0.48,1],[0.67,0.19,0.29],box:true)
            for j in -1...1 {
                part(home,0x508438,[x+0.19*Float(j),0.63,1.04],[0.26,0.2,0.27])
                part(home,j == 0 ? 0xFFF48C : 0xFF7294,[x+0.19*Float(j),0.72,1.11],[0.15,0.15,0.15])
            }
        }
        part(home,0x77382A,[0,0.57,0.92],[0.76,1.14,0.13],box:true)
        part(home,0x278879,[0,0.55,1],[0.61,1.05,0.1],box:true)
        part(home,0xFFCA4F,[0.18,0.53,1.09],[0.1,0.1,0.1])
        part(home,0xFFD9A6,[0,0.06,1.13],[0.92,0.17,0.52],box:true)
        part(home,0x6B3836,[0,1.66,0.86],[0.55,0.55,0.14])
        window(home,[0,1.66,0.94],[0.42,0.42,0.09],round:true)
    }

    private func window(_ home: Entity, _ p: Point3, _ size: Point3, round: Bool = false) {
        let glass = part(home,0xFFD469,p,size,box: !round)
        glass.model?.materials = [UnlitMaterial(color: UIColor(rgb: 0xFFDC73))]
        for s: Point3 in [[size.x,0.045,0.05],[0.045,size.y,0.05]] {
            part(home,0x945038,p + [0,0,0.05],s,box:true)
        }
    }
}

private extension UIColor {
    convenience init(rgb: Int) {
        self.init(red: CGFloat(rgb >> 16)/255, green: CGFloat((rgb >> 8) & 255)/255,
                  blue: CGFloat(rgb & 255)/255, alpha: 1)
    }
}
