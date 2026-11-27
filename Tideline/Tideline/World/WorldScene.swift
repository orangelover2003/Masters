import SceneKit
import simd

/// The single living world behind every screen: one sea at dusk, eight islands, a boat, a lighthouse.
/// The camera moves through it like a slow film camera, from shore to chart to island.
@MainActor
final class WorldScene {

    enum Shot: Equatable {
        case shore
        case chart
        case island(IslandID)
        case lantern(IslandID)
        case finale
    }

    enum Hit: Equatable { case island(IslandID), bottle }

    struct IslandNodes {
        let root: SCNNode
        let shape: IslandShape
        let lanterns: [SCNNode]
        let gold: SCNNode
        let tower: SCNNode?
        var lit: Int = 0
        var glowing = false
    }

    let scene = SCNScene()
    let cameraNode = SCNNode()
    private let rig = SCNNode()
    private(set) var islands: [IslandID: IslandNodes] = [:]
    private let boat = Props.boat()
    private var bottle: SCNNode?
    private let highlightRing: SCNNode
    weak var view: SCNView?
    private(set) var shot: Shot = .shore
    private var boatIsland: IslandID?
    var viewSize: CGSize = CGSize(width: 1024, height: 768) {
        didSet { if oldValue != viewSize { applyLens(for: shot) } }
    }

    static let boatHome = SIMD3<Float>(2.6, 0, 22.5)

    init() {
        highlightRing = WorldScene.makeHighlight()
        buildSky()
        buildLights()
        scene.rootNode.addChildNode(Ocean.make())
        for id in IslandID.allCases { buildIsland(id) }
        boat.position = SCNVector3(Self.boatHome)
        boat.eulerAngles.y = 0.5
        scene.rootNode.addChildNode(boat)
        scene.rootNode.addChildNode(highlightRing)
        scene.rootNode.addChildNode(Self.motes())
        buildCamera()
        cut(to: .shore)
    }

    // MARK: Building

    private func buildSky() {
        if let sky = WorldTextures.sky {
            scene.background.contents = sky
        } else {
            scene.background.contents = UIColor(red: 0.05, green: 0.07, blue: 0.2, alpha: 1)
        }
        let moonDirection = simd_normalize(SIMD3<Float>(-0.32, 0.30, -1))
        let moon = node(SCNPlane(width: 46, height: 46), [glowMaterial(WorldTextures.moon, tint: .white, intensity: 1.25)], at: SCNVector3(moonDirection * 240))
        moon.constraints = [SCNBillboardConstraint()]
        moon.renderingOrder = -10
        moon.castsShadow = false
        moon.name = "moon"
        scene.rootNode.addChildNode(moon)
    }

    private func buildLights() {
        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.color = UIColor(red: 0.42, green: 0.42, blue: 0.66, alpha: 1)
        ambient.light?.intensity = 420
        scene.rootNode.addChildNode(ambient)

        let moonlight = SCNNode()
        let light = SCNLight()
        light.type = .directional
        light.color = UIColor(red: 0.78, green: 0.84, blue: 1.0, alpha: 1)
        light.intensity = 700
        light.castsShadow = true
        light.shadowMode = .forward
        light.shadowRadius = 4
        light.shadowSampleCount = 8
        light.shadowColor = UIColor(white: 0, alpha: 0.45)
        light.shadowMapSize = CGSize(width: 2048, height: 2048)
        light.automaticallyAdjustsShadowProjection = true
        light.maximumShadowDistance = 90
        moonlight.light = light
        moonlight.position = SCNVector3(-0.32 * 60, 0.30 * 60, -60)
        moonlight.look(at: SCNVector3Zero)
        scene.rootNode.addChildNode(moonlight)

        let ember = SCNNode()
        ember.light = SCNLight()
        ember.light?.type = .directional
        ember.light?.color = UIColor(red: 1.0, green: 0.60, blue: 0.46, alpha: 1)
        ember.light?.intensity = 380
        ember.position = SCNVector3(40, 10, 20)
        ember.look(at: SCNVector3Zero)
        scene.rootNode.addChildNode(ember)
    }

    private func buildIsland(_ id: IslandID) {
        let shape = IslandShape(id)
        let root = SCNNode()
        root.name = "island:\(id.rawValue)"
        let c = id.chartPosition
        root.position = SCNVector3(c.x, 0, c.y)
        root.addChildNode(IslandBuilder.terrain(shape))
        root.addChildNode(IslandBuilder.shallows(shape))
        let gold = IslandBuilder.goldCoast(shape)
        root.addChildNode(gold)
        root.addChildNode(Props.scenery(for: id, shape: shape))

        var tower: SCNNode?
        if id == .lighthouse {
            let t = Props.lighthouse()
            t.position = SCNVector3(shape.surface(at: SIMD2(0.2, -0.3)) - SIMD3(0, 0.05, 0))
            root.addChildNode(t)
            tower = t
            Props.setLighthouse(t, .resting, animated: false)
        }

        var lanterns: [SCNNode] = []
        let offset: Float = Float(id.seed % 7) * 0.4
        for k in 0..<IslandID.lanternsPerIsland {
            let theta = offset + Float(k) / Float(IslandID.lanternsPerIsland) * .pi * 2
            let p = SIMD2(cos(theta), sin(theta)) * shape.coastRadius(theta) * 0.74
            let lantern = Props.lantern()
            lantern.position = SCNVector3(shape.surface(at: p) - SIMD3(0, 0.03, 0))
            root.addChildNode(lantern)
            lanterns.append(lantern)
        }

        // A generous, invisible target so a gentle tap anywhere near the island counts.
        let hitArea = SCNCylinder(radius: CGFloat(shape.radius * 1.35), height: 4)
        let invisible = SCNMaterial()
        invisible.colorBufferWriteMask = []
        invisible.writesToDepthBuffer = false
        hitArea.materials = [invisible]
        let hitNode = SCNNode(geometry: hitArea)
        hitNode.position = SCNVector3(0, 1.2, 0)
        hitNode.castsShadow = false
        root.addChildNode(hitNode)

        scene.rootNode.addChildNode(root)
        islands[id] = IslandNodes(root: root, shape: shape, lanterns: lanterns, gold: gold, tower: tower)
    }

    private func buildCamera() {
        let camera = SCNCamera()
        camera.zNear = 0.1
        camera.zFar = 1200
        camera.wantsHDR = true
        camera.wantsExposureAdaptation = false
        camera.exposureOffset = -0.15
        camera.bloomIntensity = 1.35
        camera.bloomThreshold = 0.78
        camera.bloomBlurRadius = 14
        camera.vignettingIntensity = 0.75
        camera.vignettingPower = 1.1
        camera.saturation = 1.06
        camera.contrast = 0.08
        camera.colorFringeStrength = 0.6
        camera.colorFringeIntensity = 0.4
        cameraNode.camera = camera
        cameraNode.name = "camera"
        rig.addChildNode(cameraNode)
        scene.rootNode.addChildNode(rig)
        // A slow, breathing drift, like being held on a boat.
        let drift = SCNAction.sequence([.moveBy(x: 0.35, y: 0.22, z: 0, duration: 7), .moveBy(x: -0.35, y: -0.22, z: 0, duration: 7)])
        drift.timingMode = .easeInEaseOut
        rig.runAction(.repeatForever(drift))
    }

    private static func makeHighlight() -> SCNNode {
        let ring = SCNTorus(ringRadius: 1, pipeRadius: 0.025)
        ring.ringSegmentCount = 96
        ring.materials = [material(WorldColor.gold, emission: WorldColor.gold, emissionIntensity: 2.2, lighting: .constant)]
        let n = SCNNode(geometry: ring)
        n.name = "highlight"
        n.opacity = 0
        n.castsShadow = false
        let inner = SCNNode(geometry: SCNTorus(ringRadius: 1, pipeRadius: 0.012))
        inner.geometry?.materials = [material(WorldColor.gold, emission: WorldColor.gold, emissionIntensity: 1.5, lighting: .constant)]
        inner.scale = SCNVector3(0.92, 1, 0.92)
        n.addChildNode(inner)
        return n
    }

    private static func motes() -> SCNNode {
        let p = SCNParticleSystem()
        p.particleImage = WorldTextures.spark
        p.birthRate = 7
        p.particleLifeSpan = 9
        p.particleLifeSpanVariation = 3
        p.particleSize = 0.07
        p.particleSizeVariation = 0.04
        p.particleColor = UIColor(red: 1, green: 0.86, blue: 0.6, alpha: 1)
        p.particleColorVariation = SCNVector4(0.08, 0.2, 0.2, 0)
        p.blendMode = .additive
        p.isLightingEnabled = false
        p.emitterShape = SCNBox(width: 50, height: 3, length: 46, chamferRadius: 0)
        p.birthLocation = .volume
        p.particleVelocity = 0.22
        p.spreadingAngle = 180
        p.acceleration = SCNVector3(0, 0.03, 0)
        let fade = CAKeyframeAnimation()
        fade.values = [0, 1, 1, 0]
        fade.keyTimes = [0, 0.2, 0.75, 1]
        p.propertyControllers = [.opacity: SCNParticlePropertyController(animation: fade)]
        let n = SCNNode()
        n.position = SCNVector3(0, 2, 0)
        n.addParticleSystem(p)
        return n
    }

    // MARK: Camera

    private struct Framing { var position: SIMD3<Float>; var target: SIMD3<Float>; var wide: Bool }

    private func framing(for shot: Shot) -> Framing {
        switch shot {
        case .shore:
            return Framing(position: [0, 2.0, 31.5], target: [0, 3.3, 0], wide: false)
        case .chart:
            return Framing(position: [0, 41, 27], target: [0.5, 0, -1.8], wide: true)
        case .finale:
            return Framing(position: [-6, 24, 36], target: [1, 0, -5], wide: true)
        case .island(let id), .lantern(let id):
            let close: Bool = { if case .lantern = shot { return true }; return false }()
            let c = id.chartPosition
            let d = simd_normalize(SIMD2<Float>(c.x * 0.12 + 0.15, 1))
            let distance = id.radius * (close ? 1.75 : 2.35) + (close ? 2.4 : 4.0)
            let tall: Float = id == .lighthouse ? 2.4 : 0
            let lift = (close ? 1.8 : 2.6) + id.peak * 0.5 + tall * 0.6
            let position = SIMD3(c.x + d.x * distance, lift, c.y + d.y * distance)
            let target = SIMD3(c.x - d.x * 1.5, id.peak * 0.45 + (close ? 0.2 : 1.2) + tall, c.y - d.y * 1.5)
            return Framing(position: position, target: target, wide: false)
        }
    }

    private func applyLens(for shot: Shot) {
        guard let camera = cameraNode.camera else { return }
        let portrait = viewSize.height > viewSize.width
        let wide = framing(for: shot).wide
        if portrait {
            camera.projectionDirection = .horizontal
            camera.fieldOfView = wide ? 64 : 58
        } else {
            camera.projectionDirection = .vertical
            camera.fieldOfView = wide ? 44 : 46
        }
    }

    /// Moves the camera with a long, eased glide.
    func go(to shot: Shot, duration: TimeInterval = 3.0, completion: (() -> Void)? = nil) {
        self.shot = shot
        let f = framing(for: shot)
        applyLens(for: shot)
        SCNTransaction.begin()
        SCNTransaction.animationDuration = duration
        SCNTransaction.animationTimingFunction = CAMediaTimingFunction(controlPoints: 0.45, 0.05, 0.25, 1.0)
        SCNTransaction.completionBlock = completion.map { done in { DispatchQueue.main.async(execute: done) } }
        cameraNode.position = SCNVector3(f.position)
        cameraNode.look(at: SCNVector3(f.target), up: SCNVector3(0, 1, 0), localFront: SCNVector3(0, 0, -1))
        SCNTransaction.commit()
    }

    func glide(to shot: Shot, duration: TimeInterval = 3.0) async {
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            go(to: shot, duration: duration) { c.resume() }
        }
    }

    func cut(to shot: Shot) {
        self.shot = shot
        let f = framing(for: shot)
        applyLens(for: shot)
        cameraNode.position = SCNVector3(f.position)
        cameraNode.look(at: SCNVector3(f.target), up: SCNVector3(0, 1, 0), localFront: SCNVector3(0, 0, -1))
    }

    // MARK: Lanterns and coastlines

    /// Brings the chart in line with the journal. Lanterns never go out.
    func refresh(lanterns: [IslandID: Int], glowing: Set<IslandID>, lighthouse: Props.LighthouseState, animated: Bool, onLantern: ((IslandID) -> Void)? = nil) {
        var delay: TimeInterval = animated ? 0.6 : 0
        for id in IslandID.allCases {
            guard var nodes = islands[id] else { continue }
            let target = min(lanterns[id] ?? 0, nodes.lanterns.count)
            if target > nodes.lit {
                for index in nodes.lit..<target {
                    let lantern = nodes.lanterns[index]
                    if animated {
                        let wait = delay
                        lantern.runAction(.sequence([.wait(duration: wait), .run { _ in
                            DispatchQueue.main.async {
                                Props.setLantern(lantern, lit: true, animated: true)
                                onLantern?(id)
                            }
                        }]))
                        delay += 1.3
                    } else {
                        Props.setLantern(lantern, lit: true, animated: false)
                    }
                }
                nodes.lit = target
            }
            if glowing.contains(id) && !nodes.glowing {
                nodes.glowing = true
                glowCoast(nodes, after: animated ? delay + 0.4 : 0, animated: animated)
            }
            islands[id] = nodes
        }
        if let tower = islands[.lighthouse]?.tower {
            Props.setLighthouse(tower, lighthouse, animated: animated)
        }
    }

    /// Forgets lit state (used only when a family starts over).
    func resetLanterns() {
        for (id, var nodes) in islands {
            nodes.lanterns.forEach { Props.setLantern($0, lit: false, animated: false) }
            nodes.lit = 0
            nodes.glowing = false
            nodes.gold.removeAllActions()
            nodes.gold.opacity = 0
            islands[id] = nodes
        }
        if let tower = islands[.lighthouse]?.tower { Props.setLighthouse(tower, .resting, animated: false) }
    }

    private func glowCoast(_ nodes: IslandNodes, after delay: TimeInterval, animated: Bool) {
        let gold = nodes.gold
        let pulse = SCNAction.repeatForever(.sequence([.fadeOpacity(to: 0.72, duration: 2.4), .fadeOpacity(to: 1.0, duration: 2.4)]))
        if animated {
            gold.runAction(.sequence([.wait(duration: delay), .fadeOpacity(to: 1, duration: 2.6), pulse]))
            let burst = SCNNode()
            burst.position = SCNVector3(0, 0.4, 0)
            nodes.root.addChildNode(burst)
            burst.runAction(.sequence([.wait(duration: delay + 0.3), .run { n in
                let p = Props.sparkBurst()
                p.birthRate = 500
                p.emitterShape = SCNTorus(ringRadius: CGFloat(nodes.shape.radius), pipeRadius: 0.2)
                p.particleVelocity = 0.8
                n.addParticleSystem(p)
            }]))
        } else {
            gold.opacity = 1
            gold.runAction(pulse)
        }
        let fireflies = SCNParticleSystem()
        fireflies.particleImage = WorldTextures.spark
        fireflies.birthRate = 2.5
        fireflies.particleLifeSpan = 5
        fireflies.particleSize = 0.06
        fireflies.particleColor = WorldColor.gold
        fireflies.blendMode = .additive
        fireflies.isLightingEnabled = false
        fireflies.emitterShape = SCNCylinder(radius: CGFloat(nodes.shape.radius), height: 0.5)
        fireflies.birthLocation = .volume
        fireflies.particleVelocity = 0.25
        fireflies.emittingDirection = SCNVector3(0, 1, 0)
        fireflies.spreadingAngle = 40
        let fade = CAKeyframeAnimation()
        fade.values = [0, 1, 0]
        fireflies.propertyControllers = [.opacity: SCNParticlePropertyController(animation: fade)]
        nodes.root.addParticleSystem(fireflies)
    }

    /// A gentle golden ring around the suggested island. It suggests; it never insists.
    func highlight(_ id: IslandID?) {
        highlightRing.removeAllActions()
        guard let id, let nodes = islands[id] else {
            highlightRing.runAction(.fadeOpacity(to: 0, duration: 0.6))
            return
        }
        let r = nodes.shape.radius * 1.42
        highlightRing.position = SCNVector3(nodes.root.position.x, 0.22, nodes.root.position.z)
        highlightRing.scale = SCNVector3(r, 1, r)
        highlightRing.opacity = 0
        let breathe = SCNAction.repeatForever(.sequence([
            .group([.fadeOpacity(to: 0.95, duration: 1.8), .scale(to: CGFloat(r) * 1.06, duration: 1.8)]),
            .group([.fadeOpacity(to: 0.45, duration: 1.8), .scale(to: CGFloat(r), duration: 1.8)])]))
        highlightRing.runAction(.sequence([.fadeOpacity(to: 0.8, duration: 1.0), breathe]))
    }

    // MARK: The boat

    private func mooring(for id: IslandID) -> SIMD3<Float> {
        guard let nodes = islands[id] else { return Self.boatHome }
        let c = SIMD3(nodes.root.position.x, 0, nodes.root.position.z)
        var away = Self.boatHome - c
        away.y = 0
        let dir = simd_length(away) > 0.01 ? simd_normalize(away) : SIMD3<Float>(0, 0, 1)
        let theta = atan2(dir.z, dir.x)
        return c + dir * (nodes.shape.coastRadius(theta) + 1.6)
    }

    /// The first island (other than the destination) that sits in the way of a straight leg.
    private func blocking(from a: SIMD3<Float>, to b: SIMD3<Float>, except target: IslandID?) -> IslandNodes? {
        let seg = SIMD2(b.x - a.x, b.z - a.z)
        let lengthSquared = simd_length_squared(seg)
        guard lengthSquared > 0.01 else { return nil }
        var best: (t: Float, nodes: IslandNodes)?
        for (id, nodes) in islands where id != target {
            let c = SIMD2(nodes.root.position.x - a.x, nodes.root.position.z - a.z)
            let t = simd_dot(c, seg) / lengthSquared
            guard t > 0.02, t < 0.98 else { continue }
            let closest = seg * t
            if simd_length(c - closest) < nodes.shape.radius * 1.5, t < (best?.t ?? 2) { best = (t, nodes) }
        }
        return best?.nodes
    }

    /// A course that bends around any island in the way.
    private func course(from start: SIMD3<Float>, to end: SIMD3<Float>, target: IslandID?) -> [SIMD3<Float>] {
        var legs: [SIMD3<Float>] = []
        var current = start
        for _ in 0..<3 {
            guard let nodes = blocking(from: current, to: end, except: target) else { break }
            let c = SIMD3(nodes.root.position.x, 0, nodes.root.position.z)
            let dir = simd_normalize(SIMD3(end.x - current.x, 0, end.z - current.z))
            let perp = SIMD3(-dir.z, 0, dir.x)
            let side: Float = simd_dot(c - current, perp) > 0 ? -1 : 1
            let waypoint = c + perp * side * nodes.shape.radius * 1.9
            legs.append(waypoint)
            current = waypoint
        }
        legs.append(end)
        return legs
    }

    /// Sails the little boat to an island (or home), turning gently into each leg.
    func sail(to id: IslandID?, completion: (() -> Void)? = nil) {
        let destination = id.map(mooring(for:)) ?? Self.boatHome
        let start = boat.position.vec
        let total = simd_length(SIMD2(destination.x - start.x, destination.z - start.z))
        boatIsland = id
        guard total > 0.2 else { completion?(); return }
        var actions: [SCNAction] = []
        var from = start
        let legs = course(from: start, to: destination, target: id)
        for (index, point) in legs.enumerated() {
            let delta = point - from
            let distance = simd_length(SIMD2(delta.x, delta.z))
            let heading = atan2(-delta.x, -delta.z)
            let turn = SCNAction.rotateTo(x: 0, y: CGFloat(heading), z: 0, duration: index == 0 ? 1.2 : 0.8, usesShortestUnitArc: true)
            turn.timingMode = .easeInEaseOut
            let move = SCNAction.move(to: SCNVector3(point), duration: TimeInterval(max(1.4, min(5.0, distance / 5.2))))
            move.timingMode = legs.count == 1 ? .easeInEaseOut : (index == 0 ? .easeIn : (index == legs.count - 1 ? .easeOut : .linear))
            actions.append(index == 0 ? turn : .group([turn, move]))
            if index == 0 { actions.append(move) }
            from = point
        }
        let travel = SCNAction.sequence(actions)
        Props.setWake(boat, on: true)
        boat.runAction(travel) { [weak self] in
            DispatchQueue.main.async {
                if let self { Props.setWake(self.boat, on: false) }
                completion?()
            }
        }
    }

    func voyage(to id: IslandID?) async {
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            sail(to: id) { c.resume() }
        }
    }

    // MARK: Message in a bottle

    func showBottle(_ visible: Bool) {
        if visible {
            guard bottle == nil else { return }
            let b = Props.bottle()
            b.position = SCNVector3(9, 0.05, 6)
            b.opacity = 0
            scene.rootNode.addChildNode(b)
            let drift = SCNAction.move(to: SCNVector3(2.4, 0.05, 25.5), duration: 9)
            drift.timingMode = .easeOut
            b.runAction(.group([.fadeIn(duration: 2), drift]))
            bottle = b
        } else if let b = bottle {
            bottle = nil
            b.runAction(.sequence([.group([.fadeOut(duration: 1.2), .moveBy(x: 0, y: 0.6, z: 0, duration: 1.2)]), .removeFromParentNode()]))
        }
    }

    // MARK: Picking and labels

    func hit(at point: CGPoint) -> Hit? {
        guard let view else { return nil }
        let options: [SCNHitTestOption: Any] = [.searchMode: SCNHitTestSearchMode.all.rawValue, .ignoreHiddenNodes: true]
        for result in view.hitTest(point, options: options) {
            var n: SCNNode? = result.node
            while let current = n {
                if current.name == "bottle" { return .bottle }
                if let name = current.name, name.hasPrefix("island:"), let id = IslandID(rawValue: String(name.dropFirst(7))) {
                    return .island(id)
                }
                n = current.parent
            }
        }
        return nil
    }

    /// Where each island sits on screen, for the name labels that float above them.
    func screenAnchors() -> [IslandID: CGPoint] {
        guard let view else { return [:] }
        var out: [IslandID: CGPoint] = [:]
        for (id, nodes) in islands {
            let top: Float = id == .lighthouse ? 6.2 : id.peak + 0.6
            let p = view.projectPoint(SCNVector3(nodes.root.position.x, top, nodes.root.position.z))
            guard p.z > 0, p.z < 1 else { continue }
            out[id] = CGPoint(x: CGFloat(p.x), y: CGFloat(p.y))
        }
        return out
    }
}

