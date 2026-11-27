import SceneKit
import simd

enum Props {

    // MARK: Lanterns — five per island; each story lights one.

    static func lantern() -> SCNNode {
        let root = SCNNode()
        root.name = "lantern"
        root.addChildNode(node(SCNCylinder(radius: 0.035, height: 0.55), [material(WorldColor.darkWood)], at: SCNVector3(0, 0.275, 0)))
        let glass = node(SCNBox(width: 0.17, height: 0.21, length: 0.17, chamferRadius: 0.03),
                         [material(UIColor(red: 0.20, green: 0.16, blue: 0.12, alpha: 1), emission: .black, lighting: .blinn)],
                         at: SCNVector3(0, 0.66, 0), name: "glass")
        root.addChildNode(glass)
        let cap = SCNPyramid(width: 0.22, height: 0.12, length: 0.22)
        root.addChildNode(node(cap, [material(WorldColor.darkWood)], at: SCNVector3(0, 0.77, 0)))
        let halo = node(SCNPlane(width: 1.5, height: 1.5), [glowMaterial(WorldTextures.glow, tint: WorldColor.warmLamp, intensity: 1.4)], at: SCNVector3(0, 0.66, 0), name: "halo")
        halo.constraints = [SCNBillboardConstraint()]
        halo.opacity = 0
        halo.castsShadow = false
        halo.renderingOrder = 10
        root.addChildNode(halo)
        return root
    }

    static func setLantern(_ lantern: SCNNode, lit: Bool, animated: Bool) {
        guard let glass = lantern.childNode(withName: "glass", recursively: false),
              let halo = lantern.childNode(withName: "halo", recursively: false) else { return }
        let m = glass.geometry?.firstMaterial
        if lit {
            m?.emission.contents = WorldColor.warmLamp
            m?.diffuse.contents = UIColor(red: 1.0, green: 0.86, blue: 0.6, alpha: 1)
            if animated {
                m?.emission.intensity = 0
                halo.opacity = 0
                halo.scale = SCNVector3(0.2, 0.2, 0.2)
                let grow = SCNAction.group([.fadeOpacity(to: 1, duration: 0.9), .scale(to: 2.4, duration: 0.9)])
                grow.timingMode = .easeOut
                let settle = SCNAction.scale(to: 1.0, duration: 1.6)
                settle.timingMode = .easeInEaseOut
                halo.runAction(.sequence([grow, settle, flicker()]))
                glass.runAction(.customAction(duration: 1.2) { _, t in
                    m?.emission.intensity = 3.0 * CGFloat(t / 1.2)
                })
                lantern.addParticleSystem(sparkBurst())
            } else {
                m?.emission.intensity = 3.0
                halo.opacity = 0.95
                halo.runAction(flicker())
            }
        } else {
            m?.emission.contents = UIColor.black
            halo.removeAllActions()
            halo.opacity = 0
        }
    }

    private static func flicker() -> SCNAction {
        .repeatForever(.sequence([
            .fadeOpacity(to: 0.82, duration: 0.9),
            .fadeOpacity(to: 1.0, duration: 0.7),
            .fadeOpacity(to: 0.9, duration: 1.1),
            .fadeOpacity(to: 1.0, duration: 0.8)]))
    }

    static func sparkBurst(color: UIColor = WorldColor.gold) -> SCNParticleSystem {
        let p = SCNParticleSystem()
        p.particleImage = WorldTextures.spark
        p.birthRate = 160
        p.emissionDuration = 0.25
        p.loops = false
        p.particleLifeSpan = 1.6
        p.particleLifeSpanVariation = 0.6
        p.particleVelocity = 1.4
        p.particleVelocityVariation = 0.8
        p.spreadingAngle = 180
        p.particleSize = 0.07
        p.particleSizeVariation = 0.04
        p.particleColor = color
        p.blendMode = .additive
        p.isLightingEnabled = false
        p.acceleration = SCNVector3(0, 0.6, 0)
        p.emitterShape = SCNSphere(radius: 0.1)
        let fade = CAKeyframeAnimation()
        fade.values = [1, 1, 0]
        fade.keyTimes = [0, 0.6, 1]
        p.propertyControllers = [.opacity: SCNParticlePropertyController(animation: fade)]
        return p
    }

    // MARK: The Lighthouse — opens after four islands, and shines when it is lit.

    static func lighthouse() -> SCNNode {
        let root = SCNNode()
        root.name = "lighthouseTower"
        root.addChildNode(node(SCNCylinder(radius: 0.78, height: 0.4), [material(WorldColor.stone)], at: SCNVector3(0, 0.2, 0)))
        let bands = 5
        let bandHeight: CGFloat = 0.72
        for i in 0..<bands {
            let bottom = 0.56 - CGFloat(i) * 0.035
            let top = bottom - 0.035
            let cone = SCNCone(topRadius: top, bottomRadius: bottom, height: bandHeight)
            cone.radialSegmentCount = 18
            let color = i % 2 == 0 ? WorldColor.whitewash : UIColor(red: 0.72, green: 0.22, blue: 0.22, alpha: 1)
            root.addChildNode(node(cone, [material(color)], at: SCNVector3(0, 0.4 + bandHeight * (CGFloat(i) + 0.5), 0)))
        }
        let topY = 0.4 + bandHeight * CGFloat(bands)
        root.addChildNode(node(SCNCylinder(radius: 0.56, height: 0.08), [material(WorldColor.darkWood)], at: SCNVector3(0, topY + 0.04, 0)))
        root.addChildNode(node(SCNTorus(ringRadius: 0.5, pipeRadius: 0.018), [material(WorldColor.darkWood)], at: SCNVector3(0, topY + 0.24, 0)))
        let lamp = node(SCNCylinder(radius: 0.3, height: 0.5),
                        [material(UIColor(red: 0.95, green: 0.85, blue: 0.62, alpha: 1), emission: WorldColor.warmLamp, emissionIntensity: 0.15, lighting: .blinn)],
                        at: SCNVector3(0, topY + 0.33, 0), name: "lamp")
        root.addChildNode(lamp)
        let roof = SCNCone(topRadius: 0.02, bottomRadius: 0.42, height: 0.42)
        root.addChildNode(node(roof, [material(UIColor(red: 0.62, green: 0.18, blue: 0.18, alpha: 1))], at: SCNVector3(0, topY + 0.79, 0)))

        let halo = node(SCNPlane(width: 3.2, height: 3.2), [glowMaterial(WorldTextures.glow, tint: WorldColor.warmLamp, intensity: 1.5)], at: lamp.position, name: "lampHalo")
        halo.constraints = [SCNBillboardConstraint()]
        halo.opacity = 0.1
        halo.renderingOrder = 10
        root.addChildNode(halo)

        let pivot = SCNNode()
        pivot.name = "beamPivot"
        pivot.position = lamp.position
        for angle in [Float(0), .pi] {
            let beam = SCNNode(geometry: beamGeometry(length: 22, spread: 2.6))
            beam.eulerAngles.y = angle
            beam.castsShadow = false
            beam.renderingOrder = 11
            pivot.addChildNode(beam)
        }
        pivot.opacity = 0
        pivot.runAction(.repeatForever(.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 14)))
        root.addChildNode(pivot)

        let light = SCNLight()
        light.type = .omni
        light.color = WorldColor.warmLamp
        light.intensity = 0
        light.attenuationStartDistance = 0
        light.attenuationEndDistance = 18
        let lightNode = SCNNode()
        lightNode.light = light
        lightNode.name = "lampLight"
        lightNode.position = lamp.position
        root.addChildNode(lightNode)
        return root
    }

    enum LighthouseState { case resting, open, lit }

    static func setLighthouse(_ tower: SCNNode, _ state: LighthouseState, animated: Bool) {
        let lamp = tower.childNode(withName: "lamp", recursively: false)
        let halo = tower.childNode(withName: "lampHalo", recursively: false)
        let beams = tower.childNode(withName: "beamPivot", recursively: false)
        let light = tower.childNode(withName: "lampLight", recursively: false)?.light
        let values: (emission: CGFloat, halo: CGFloat, beam: CGFloat, light: CGFloat) = {
            switch state {
            case .resting: return (0.15, 0.08, 0, 0)
            case .open: return (1.4, 0.55, 0.35, 250)
            case .lit: return (4.0, 1.0, 1.0, 1100)
            }
        }()
        SCNTransaction.begin()
        SCNTransaction.animationDuration = animated ? 3.0 : 0
        lamp?.geometry?.firstMaterial?.emission.intensity = values.emission
        halo?.opacity = values.halo
        beams?.opacity = values.beam
        light?.intensity = values.light
        SCNTransaction.commit()
    }

    /// A hollow cone of light, brightest at the lamp and fading to nothing.
    static func beamGeometry(length: Float, spread: Float) -> SCNGeometry {
        var mesh = MeshBuilder()
        let segments = 20
        var near: [UInt32] = [], far: [UInt32] = []
        for s in 0...segments {
            let a = Float(s) / Float(segments) * .pi * 2
            let ring = SIMD2(cos(a), sin(a))
            let v = CGFloat(s) / CGFloat(segments)
            near.append(mesh.vertex(SIMD3(0.08, ring.x * 0.12, ring.y * 0.12), normal: [0, 1, 0], uv: CGPoint(x: 0, y: v)))
            far.append(mesh.vertex(SIMD3(length, ring.x * spread * 0.5, ring.y * spread), normal: [0, 1, 0], uv: CGPoint(x: 1, y: v)))
        }
        for s in 0..<segments {
            mesh.index(near[s], far[s], near[s + 1])
            mesh.index(near[s + 1], far[s], far[s + 1])
        }
        let g = mesh.geometry()
        g.materials = [glowMaterial(WorldTextures.beam, tint: UIColor(red: 1, green: 0.88, blue: 0.62, alpha: 1), intensity: 0.55)]
        return g
    }

    // MARK: The storyteller's boat, with its own small light at the stern.

    static func boat() -> SCNNode {
        let root = SCNNode()
        root.name = "boat"
        let bob = SCNNode()
        bob.name = "bob"
        root.addChildNode(bob)

        var hull = MeshBuilder()
        let bow: SIMD3<Float> = [0, 0.26, -0.95], pl: SIMD3<Float> = [-0.32, 0.26, -0.2], sl: SIMD3<Float> = [-0.27, 0.26, 0.62]
        let sr: SIMD3<Float> = [0.27, 0.26, 0.62], pr: SIMD3<Float> = [0.32, 0.26, -0.2]
        let kb: SIMD3<Float> = [0, -0.14, -0.62], ks: SIMD3<Float> = [0, -0.14, 0.5]
        let centre: SIMD3<Float> = [0, 0.06, 0]
        let paint: SIMD4<Float> = [0.20, 0.36, 0.56, 1], trim: SIMD4<Float> = [0.86, 0.80, 0.68, 1], deck: SIMD4<Float> = [0.55, 0.40, 0.27, 1]
        hull.triangle(bow, pl, kb, color: paint, outwardFrom: centre)
        hull.triangle(pl, sl, ks, color: paint, outwardFrom: centre)
        hull.triangle(pl, ks, kb, color: paint, outwardFrom: centre)
        hull.triangle(bow, pr, kb, color: paint, outwardFrom: centre)
        hull.triangle(pr, sr, ks, color: paint, outwardFrom: centre)
        hull.triangle(pr, ks, kb, color: paint, outwardFrom: centre)
        hull.triangle(sl, sr, ks, color: trim, outwardFrom: centre)
        hull.triangle(bow, pr, pl, color: deck, upward: true)
        hull.triangle(pl, pr, sr, color: deck, upward: true)
        hull.triangle(pl, sr, sl, color: deck, upward: true)
        let hullGeometry = hull.geometry()
        hullGeometry.materials = [material(.white)]
        bob.addChildNode(SCNNode(geometry: hullGeometry))

        bob.addChildNode(node(SCNCylinder(radius: 0.025, height: 1.45), [material(WorldColor.darkWood)], at: SCNVector3(0, 0.95, -0.15)))

        var sails = MeshBuilder()
        let sailColour: SIMD4<Float> = [0.97, 0.92, 0.82, 1]
        sails.triangle([0, 0.34, -0.11], [0, 1.6, -0.14], [0, 0.36, 0.58], color: sailColour)
        sails.triangle([0, 0.34, -0.2], [0, 1.4, -0.18], [0, 0.3, -0.85], color: sailColour * SIMD4(0.93, 0.93, 0.93, 1))
        let sailGeometry = sails.geometry()
        sailGeometry.materials = [material(.white, emission: UIColor(red: 0.30, green: 0.26, blue: 0.24, alpha: 1), doubleSided: true)]
        let sailNode = SCNNode(geometry: sailGeometry)
        sailNode.name = "sails"
        bob.addChildNode(sailNode)

        let lamp = node(SCNSphere(radius: 0.06), [material(WorldColor.warmLamp, emission: WorldColor.warmLamp, emissionIntensity: 3)], at: SCNVector3(0, 0.52, 0.62))
        bob.addChildNode(lamp)
        bob.addChildNode(node(SCNCylinder(radius: 0.012, height: 0.26), [material(WorldColor.darkWood)], at: SCNVector3(0, 0.38, 0.62)))
        let halo = node(SCNPlane(width: 1.1, height: 1.1), [glowMaterial(WorldTextures.glow, tint: WorldColor.warmLamp, intensity: 1.2)], at: lamp.position)
        halo.constraints = [SCNBillboardConstraint()]
        halo.renderingOrder = 10
        bob.addChildNode(halo)

        bob.runAction(.bob(height: 0.07, duration: 3.2))
        bob.runAction(.rock(angle: 0.05, duration: 4.4, axis: SCNVector3(0, 0, 1)))
        bob.runAction(.rock(angle: 0.035, duration: 5.6, axis: SCNVector3(1, 0, 0)))

        let wake = SCNParticleSystem()
        wake.particleImage = WorldTextures.softGlow
        wake.birthRate = 0
        wake.particleLifeSpan = 2.4
        wake.particleSize = 0.18
        wake.particleSizeVariation = 0.08
        wake.particleColor = UIColor(white: 0.95, alpha: 0.6)
        wake.blendMode = .additive
        wake.isLightingEnabled = false
        wake.emitterShape = SCNBox(width: 0.4, height: 0.01, length: 0.05, chamferRadius: 0)
        wake.particleVelocity = 0.15
        wake.spreadingAngle = 60
        let grow = CAKeyframeAnimation()
        grow.values = [0.5, 2.2]
        wake.propertyControllers = [.size: SCNParticlePropertyController(animation: grow)]
        let wakeNode = SCNNode()
        wakeNode.name = "wake"
        wakeNode.position = SCNVector3(0, 0.02, 0.6)
        wakeNode.addParticleSystem(wake)
        root.addChildNode(wakeNode)
        root.scale = SCNVector3(1.25, 1.25, 1.25)
        return root
    }

    static func setWake(_ boat: SCNNode, on: Bool) {
        boat.childNode(withName: "wake", recursively: false)?.particleSystems?.first?.birthRate = on ? 26 : 0
    }

    // MARK: A message in a bottle

    static func bottle() -> SCNNode {
        let root = SCNNode()
        root.name = "bottle"
        let body = SCNNode()
        body.eulerAngles = SCNVector3(0, 0.4, Float.pi / 2.3)
        let glass = SCNMaterial()
        glass.lightingModel = .blinn
        glass.diffuse.contents = UIColor(red: 0.45, green: 0.80, blue: 0.70, alpha: 1)
        glass.transparency = 0.55
        glass.specular.contents = UIColor.white
        glass.shininess = 60
        glass.isDoubleSided = true
        body.addChildNode(node(SCNCylinder(radius: 0.13, height: 0.44), [glass]))
        body.addChildNode(node(SCNCylinder(radius: 0.055, height: 0.16), [glass], at: SCNVector3(0, 0.3, 0)))
        body.addChildNode(node(SCNCylinder(radius: 0.06, height: 0.07), [material(WorldColor.wood)], at: SCNVector3(0, 0.41, 0)))
        body.addChildNode(node(SCNCylinder(radius: 0.07, height: 0.32), [material(WorldColor.sail, emission: UIColor(red: 1, green: 0.9, blue: 0.7, alpha: 1), emissionIntensity: 0.9)]))
        root.addChildNode(body)
        let halo = node(SCNPlane(width: 1.6, height: 1.6), [glowMaterial(WorldTextures.glow, tint: UIColor(red: 0.75, green: 1, blue: 0.9, alpha: 1), intensity: 1)], at: SCNVector3Zero)
        halo.constraints = [SCNBillboardConstraint()]
        halo.renderingOrder = 10
        halo.runAction(.repeatForever(.sequence([.fadeOpacity(to: 0.45, duration: 1.4), .fadeOpacity(to: 1, duration: 1.4)])))
        root.addChildNode(halo)
        body.runAction(.rock(angle: 0.18, duration: 3.6, axis: SCNVector3(1, 0, 0)))
        root.runAction(.bob(height: 0.1, duration: 2.8))
        root.scale = SCNVector3(1.6, 1.6, 1.6)
        return root
    }

    // MARK: Island scenery

    static func house(wall: UIColor, roof: UIColor, width: CGFloat = 0.6, depth: CGFloat = 0.5, height: CGFloat = 0.45, window: Bool = true) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(node(SCNBox(width: width, height: height, length: depth, chamferRadius: 0.01), [material(wall)], at: SCNVector3(0, Float(height) / 2, 0)))
        let r = SCNPyramid(width: width * 1.12, height: height * 0.7, length: depth * 1.12)
        root.addChildNode(node(r, [material(roof)], at: SCNVector3(0, Float(height), 0)))
        if window {
            let w = node(SCNPlane(width: width * 0.22, height: height * 0.3), [material(WorldColor.warmLamp, emission: WorldColor.warmLamp, emissionIntensity: 1.6, lighting: .constant)],
                         at: SCNVector3(Float(width) * 0.18, Float(height) * 0.55, Float(depth) / 2 + 0.006))
            root.addChildNode(w)
        }
        return root
    }

    static func pine(_ scale: Float, color: UIColor = UIColor(red: 0.16, green: 0.34, blue: 0.28, alpha: 1)) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(node(SCNCylinder(radius: 0.04, height: 0.25), [material(WorldColor.darkWood)], at: SCNVector3(0, 0.12, 0)))
        for (i, r) in [CGFloat(0.32), 0.25, 0.17].enumerated() {
            let cone = SCNCone(topRadius: 0, bottomRadius: r, height: 0.42)
            cone.radialSegmentCount = 7
            root.addChildNode(node(cone, [material(color)], at: SCNVector3(0, 0.38 + Float(i) * 0.22, 0)))
        }
        root.scale = SCNVector3(scale, scale, scale)
        return root
    }

    static func roundTree(_ scale: Float, color: UIColor) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(node(SCNCylinder(radius: 0.045, height: 0.4), [material(WorldColor.darkWood)], at: SCNVector3(0, 0.2, 0)))
        let crown = SCNSphere(radius: 0.3)
        crown.segmentCount = 7
        root.addChildNode(node(crown, [material(color)], at: SCNVector3(0, 0.55, 0)))
        root.scale = SCNVector3(scale, scale, scale)
        return root
    }

    static func rock(_ size: CGFloat, rng: inout SeededRandom) -> SCNNode {
        let g = SCNSphere(radius: size)
        g.segmentCount = 5
        let n = node(g, [material(UIColor(red: 0.48, green: 0.47, blue: 0.52, alpha: 1))])
        n.scale = SCNVector3(rng.range(0.8, 1.3), rng.range(0.5, 0.85), rng.range(0.8, 1.2))
        n.eulerAngles.y = rng.range(0, 6)
        return n
    }

    static func smoke() -> SCNParticleSystem {
        let p = SCNParticleSystem()
        p.particleImage = WorldTextures.softGlow
        p.birthRate = 3
        p.particleLifeSpan = 4.5
        p.particleSize = 0.12
        p.particleColor = UIColor(white: 0.75, alpha: 0.35)
        p.blendMode = .alpha
        p.isLightingEnabled = false
        p.particleVelocity = 0.35
        p.spreadingAngle = 12
        p.emittingDirection = SCNVector3(0.2, 1, 0)
        let grow = CAKeyframeAnimation()
        grow.values = [0.6, 3.2]
        let fade = CAKeyframeAnimation()
        fade.values = [0, 0.8, 0]
        fade.keyTimes = [0, 0.2, 1]
        p.propertyControllers = [.size: SCNParticlePropertyController(animation: grow), .opacity: SCNParticlePropertyController(animation: fade)]
        return p
    }

    static func stringLights(from a: SIMD3<Float>, to b: SIMD3<Float>, count: Int) -> SCNNode {
        let root = SCNNode()
        let colours = [WorldColor.gold, UIColor(red: 1, green: 0.55, blue: 0.5, alpha: 1), WorldColor.seafoam, UIColor(red: 0.7, green: 0.7, blue: 1, alpha: 1)]
        for i in 0..<count {
            let t = Float(i) / Float(max(1, count - 1))
            var p = a + (b - a) * t
            p.y -= sin(t * .pi) * 0.12
            let c = colours[i % colours.count]
            let bulb = node(SCNSphere(radius: 0.035), [material(c, emission: c, emissionIntensity: 2.5, lighting: .constant)], at: SCNVector3(p))
            root.addChildNode(bulb)
        }
        return root
    }

    /// Places a prop on the island's surface at a local position.
    static func place(_ prop: SCNNode, on shape: IslandShape, at p: SIMD2<Float>, yaw: Float = 0, sink: Float = 0.02) -> SCNNode {
        prop.position = SCNVector3(p.x, shape.height(p) - sink, p.y)
        prop.eulerAngles.y = yaw
        prop.castsShadow = true
        return prop
    }

    /// Each island has its own character: harbour houses, a pier with lights, a shipyard crane…
    static func scenery(for id: IslandID, shape: IslandShape) -> SCNNode {
        let root = SCNNode()
        root.name = "scenery"
        var rng = SeededRandom(id.seed &+ 7)
        func polar(_ angle: Float, _ fraction: Float) -> SIMD2<Float> {
            SIMD2(cos(angle), sin(angle)) * shape.coastRadius(angle) * fraction
        }
        let pastel: [UIColor] = [UIColor(red: 0.95, green: 0.80, blue: 0.70, alpha: 1), UIColor(red: 0.78, green: 0.88, blue: 0.92, alpha: 1),
                                 UIColor(red: 0.98, green: 0.92, blue: 0.70, alpha: 1), UIColor(red: 0.88, green: 0.78, blue: 0.92, alpha: 1),
                                 WorldColor.whitewash]
        switch id {
        case .harbour:
            for i in 0..<5 {
                let a = Float(i) * 0.55 + 1.2
                root.addChildNode(place(house(wall: pastel[i % pastel.count], roof: WorldColor.slate, width: 0.5, depth: 0.42, height: CGFloat(rng.range(0.38, 0.55))),
                                        on: shape, at: polar(a, 0.42), yaw: -a + .pi / 2))
            }
            let chapel = place(house(wall: WorldColor.stone, roof: WorldColor.slate, width: 0.55, depth: 0.85, height: 0.6), on: shape, at: polar(4.6, 0.22), yaw: 0.3)
            root.addChildNode(chapel)
            for i in 0..<7 {
                let a = 5.4 + Float(i) * 0.09
                let p = SIMD2(cos(a), sin(a)) * shape.coastRadius(a) * (1.0 + Float(i) * 0.04)
                root.addChildNode(node(SCNBox(width: 0.3, height: 0.35, length: 0.3, chamferRadius: 0.02), [material(WorldColor.stone)], at: SCNVector3(p.x, 0.1, p.y)))
            }
            root.addChildNode(pine(0.9)); root.childNodes.last?.position = SCNVector3(shape.surface(at: polar(3.4, 0.3)))
        case .rockpools:
            for i in 0..<14 {
                let a = rng.range(0, .pi * 2)
                let size = CGFloat(rng.range(0.12, 0.3))
                let where_ = polar(a, rng.range(0.55, 1.05))
                let stone = rock(size, rng: &rng)
                root.addChildNode(place(stone, on: shape, at: where_, sink: 0.05))
                _ = i
            }
            for i in 0..<3 {
                let pool = SCNCylinder(radius: CGFloat(rng.range(0.22, 0.34)), height: 0.02)
                let p = polar(Float(i) * 2.1 + 0.4, 0.62)
                root.addChildNode(node(pool, [material(UIColor(red: 0.30, green: 0.70, blue: 0.75, alpha: 1), emission: UIColor(red: 0.1, green: 0.35, blue: 0.4, alpha: 1), lighting: .blinn)],
                                       at: SCNVector3(p.x, shape.height(p) + 0.02, p.y)))
            }
            root.addChildNode(place(house(wall: WorldColor.whitewash, roof: UIColor(red: 0.3, green: 0.5, blue: 0.6, alpha: 1), width: 0.45, depth: 0.4, height: 0.4), on: shape, at: polar(1.0, 0.2), yaw: 0.5))
        case .pier:
            let a: Float = 0.9
            let start = SIMD2(cos(a), sin(a)) * shape.coastRadius(a) * 0.8
            let dir = SIMD2(cos(a), sin(a))
            let length: Float = 4.2
            let mid = start + dir * length / 2
            let deck = node(SCNBox(width: CGFloat(length), height: 0.06, length: 0.42, chamferRadius: 0), [material(WorldColor.wood)], at: SCNVector3(mid.x, 0.42, mid.y))
            deck.eulerAngles.y = -a
            root.addChildNode(deck)
            for i in 0...8 {
                let p = start + dir * (Float(i) / 8 * length)
                for side in [Float(-0.17), 0.17] {
                    let off = SIMD2(-dir.y, dir.x) * side
                    root.addChildNode(node(SCNCylinder(radius: 0.03, height: 0.8), [material(WorldColor.darkWood)], at: SCNVector3(p.x + off.x, 0.02, p.y + off.y)))
                }
            }
            let end = start + dir * length
            let pavilion = house(wall: WorldColor.whitewash, roof: UIColor(red: 0.85, green: 0.35, blue: 0.35, alpha: 1), width: 0.7, depth: 0.7, height: 0.45)
            pavilion.position = SCNVector3(end.x, 0.45, end.y)
            root.addChildNode(pavilion)
            root.addChildNode(stringLights(from: SIMD3(start.x, 0.9, start.y), to: SIMD3(end.x, 1.05, end.y), count: 14))
            for i in 0..<3 {
                root.addChildNode(place(house(wall: pastel[(i + 1) % pastel.count], roof: WorldColor.brick, width: 0.42, depth: 0.42, height: 0.38), on: shape, at: polar(2.2 + Float(i) * 0.7, 0.4), yaw: Float(i)))
            }
        case .shipyard:
            let shed = house(wall: UIColor(red: 0.55, green: 0.42, blue: 0.36, alpha: 1), roof: WorldColor.slate, width: 1.2, depth: 0.8, height: 0.6)
            root.addChildNode(place(shed, on: shape, at: polar(3.6, 0.3), yaw: 0.2))
            let crane = SCNNode()
            crane.addChildNode(node(SCNBox(width: 0.14, height: 2.2, length: 0.14, chamferRadius: 0), [material(UIColor(red: 0.85, green: 0.62, blue: 0.22, alpha: 1))], at: SCNVector3(0, 1.1, 0)))
            crane.addChildNode(node(SCNBox(width: 1.8, height: 0.1, length: 0.1, chamferRadius: 0), [material(UIColor(red: 0.85, green: 0.62, blue: 0.22, alpha: 1))], at: SCNVector3(0.6, 2.15, 0)))
            crane.addChildNode(node(SCNCylinder(radius: 0.008, height: 0.9), [material(WorldColor.darkWood)], at: SCNVector3(1.35, 1.7, 0)))
            root.addChildNode(place(crane, on: shape, at: polar(0.4, 0.55), yaw: -0.4))
            let hull = SCNCapsule(capRadius: 0.32, height: 1.9)
            let ship = node(hull, [material(UIColor(red: 0.38, green: 0.20, blue: 0.18, alpha: 1))])
            ship.eulerAngles = SCNVector3(0, 0, Float.pi / 2)
            ship.scale = SCNVector3(1, 1, 0.7)
            root.addChildNode(place(ship, on: shape, at: polar(1.0, 0.62), yaw: 0.9, sink: -0.2))
            for i in 0..<3 { root.addChildNode(place(pine(0.7), on: shape, at: polar(4.6 + Float(i) * 0.4, 0.55))) }
        case .hearthCove:
            let cottage = house(wall: WorldColor.whitewash, roof: UIColor(red: 0.42, green: 0.30, blue: 0.24, alpha: 1), width: 0.9, depth: 0.6, height: 0.55)
            let chimney = node(SCNBox(width: 0.12, height: 0.35, length: 0.12, chamferRadius: 0), [material(WorldColor.brick)], at: SCNVector3(0.28, 0.75, 0))
            let smokeNode = SCNNode()
            smokeNode.position = SCNVector3(0.28, 0.95, 0)
            smokeNode.addParticleSystem(smoke())
            cottage.addChildNode(chimney)
            cottage.addChildNode(smokeNode)
            root.addChildNode(place(cottage, on: shape, at: polar(2.0, 0.15), yaw: 0.6))
            for i in 0..<6 {
                let colour = UIColor(red: CGFloat(rng.range(0.30, 0.45)), green: CGFloat(rng.range(0.50, 0.62)), blue: 0.28, alpha: 1)
                root.addChildNode(place(roundTree(rng.range(0.75, 1.1), color: colour), on: shape, at: polar(Float(i) * 1.05 + 0.3, rng.range(0.4, 0.58))))
            }
            for i in 0..<5 {
                let p = polar(3.2 + Float(i) * 0.12, 0.32)
                let c = [UIColor(red: 1, green: 0.6, blue: 0.7, alpha: 1), WorldColor.gold, UIColor(red: 0.9, green: 0.9, blue: 1, alpha: 1)][i % 3]
                root.addChildNode(node(SCNSphere(radius: 0.06), [material(c, emission: c, emissionIntensity: 0.3)], at: SCNVector3(shape.surface(at: p))))
            }
        case .farShore:
            for i in 0..<9 {
                root.addChildNode(place(pine(rng.range(0.7, 1.15)), on: shape, at: polar(rng.range(0, .pi * 2), rng.range(0.45, 0.75))))
                _ = i
            }
            let flag = SCNNode()
            flag.addChildNode(node(SCNCylinder(radius: 0.015, height: 0.8), [material(WorldColor.darkWood)], at: SCNVector3(0, 0.4, 0)))
            let cloth = node(SCNPlane(width: 0.32, height: 0.2), [material(UIColor(red: 0.85, green: 0.25, blue: 0.25, alpha: 1), doubleSided: true)], at: SCNVector3(0.16, 0.7, 0))
            cloth.runAction(.rock(angle: 0.25, duration: 2.2, axis: SCNVector3(0, 1, 0)))
            flag.addChildNode(cloth)
            let top = shape.surface(at: .zero)
            var highest = SIMD2<Float>(0, 0)
            var best = top.y
            for _ in 0..<40 {
                let p = SIMD2(rng.range(-1, 1), rng.range(-1, 1)) * shape.radius * 0.5
                if shape.height(p) > best { best = shape.height(p); highest = p }
            }
            root.addChildNode(place(flag, on: shape, at: highest))
        case .sunlitBay:
            for i in 0..<6 {
                let a = 3.8 + Float(i) * 0.22
                root.addChildNode(place(house(wall: pastel[i % pastel.count], roof: pastel[(i + 2) % pastel.count], width: 0.3, depth: 0.3, height: 0.36, window: false),
                                        on: shape, at: polar(a, 0.74), yaw: -a + .pi / 2))
            }
            let umbrella = SCNNode()
            umbrella.addChildNode(node(SCNCylinder(radius: 0.012, height: 0.55), [material(WorldColor.whitewash)], at: SCNVector3(0, 0.27, 0)))
            umbrella.addChildNode(node(SCNCone(topRadius: 0, bottomRadius: 0.32, height: 0.14), [material(UIColor(red: 0.95, green: 0.45, blue: 0.40, alpha: 1))], at: SCNVector3(0, 0.58, 0)))
            root.addChildNode(place(umbrella, on: shape, at: polar(5.4, 0.8)))
            for i in 0..<12 {
                let p = polar(rng.range(0, .pi * 2), rng.range(0.15, 0.55))
                let c = [UIColor(red: 1, green: 0.85, blue: 0.3, alpha: 1), UIColor(red: 1, green: 0.55, blue: 0.6, alpha: 1), UIColor(red: 0.75, green: 0.6, blue: 1, alpha: 1)][i % 3]
                root.addChildNode(node(SCNSphere(radius: 0.05), [material(c, emission: c, emissionIntensity: 0.25)], at: SCNVector3(shape.surface(at: p))))
            }
            for i in 0..<3 { root.addChildNode(place(roundTree(0.9, color: UIColor(red: 0.5, green: 0.62, blue: 0.3, alpha: 1)), on: shape, at: polar(1.0 + Float(i) * 0.8, 0.35))) }
        case .lighthouse:
            for i in 0..<8 {
                let size = CGFloat(rng.range(0.15, 0.32))
                let where_ = polar(rng.range(0, .pi * 2), rng.range(0.7, 1.05))
                let stone = rock(size, rng: &rng)
                root.addChildNode(place(stone, on: shape, at: where_, sink: 0.06))
                _ = i
            }
            root.addChildNode(place(house(wall: WorldColor.whitewash, roof: UIColor(red: 0.62, green: 0.18, blue: 0.18, alpha: 1), width: 0.6, depth: 0.45, height: 0.4), on: shape, at: polar(3.8, 0.45), yaw: 0.4))
        }
        return root
    }
}
