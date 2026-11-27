import SceneKit
import UIKit
import simd

// MARK: - Colours

extension UIColor {
    convenience init(_ v: SIMD3<Float>, alpha: CGFloat = 1) {
        self.init(red: CGFloat(v.x), green: CGFloat(v.y), blue: CGFloat(v.z), alpha: alpha)
    }
}

enum WorldColor {
    static let gold = UIColor(red: 1.0, green: 0.78, blue: 0.42, alpha: 1)
    static let warmLamp = UIColor(red: 1.0, green: 0.70, blue: 0.36, alpha: 1)
    static let seafoam = UIColor(red: 0.56, green: 0.96, blue: 0.86, alpha: 1)
    static let stone = UIColor(red: 0.62, green: 0.60, blue: 0.62, alpha: 1)
    static let darkWood = UIColor(red: 0.26, green: 0.18, blue: 0.14, alpha: 1)
    static let wood = UIColor(red: 0.52, green: 0.36, blue: 0.24, alpha: 1)
    static let whitewash = UIColor(red: 0.93, green: 0.91, blue: 0.86, alpha: 1)
    static let slate = UIColor(red: 0.30, green: 0.32, blue: 0.40, alpha: 1)
    static let brick = UIColor(red: 0.70, green: 0.32, blue: 0.28, alpha: 1)
    static let sail = UIColor(red: 0.96, green: 0.91, blue: 0.80, alpha: 1)
}

func material(_ color: UIColor, emission: UIColor? = nil, emissionIntensity: CGFloat = 1, lighting: SCNMaterial.LightingModel = .lambert, doubleSided: Bool = false) -> SCNMaterial {
    let m = SCNMaterial()
    m.lightingModel = lighting
    m.diffuse.contents = color
    if let emission {
        m.emission.contents = emission
        m.emission.intensity = emissionIntensity
    }
    m.isDoubleSided = doubleSided
    return m
}

/// A glowing sprite material: additive, unlit, never hides what's behind it.
func glowMaterial(_ image: UIImage, tint: UIColor, intensity: CGFloat = 1) -> SCNMaterial {
    let m = SCNMaterial()
    m.lightingModel = .constant
    m.diffuse.contents = image
    m.multiply.contents = tint
    m.diffuse.intensity = intensity
    m.blendMode = .add
    m.writesToDepthBuffer = false
    m.isDoubleSided = true
    return m
}

func node(_ geometry: SCNGeometry, _ materials: [SCNMaterial], at position: SCNVector3 = SCNVector3Zero, name: String? = nil) -> SCNNode {
    geometry.materials = materials
    let n = SCNNode(geometry: geometry)
    n.position = position
    n.name = name
    return n
}

// MARK: - Textures, painted in code

enum WorldTextures {
    static let glow: UIImage = radial(size: 128, stops: [(0, 1.0), (0.18, 0.75), (0.45, 0.22), (1, 0)])
    static let softGlow: UIImage = radial(size: 128, stops: [(0, 0.6), (0.5, 0.18), (1, 0)])
    static let spark: UIImage = radial(size: 32, stops: [(0, 1), (0.35, 0.5), (1, 0)])

    static let moon: UIImage = {
        let s: CGFloat = 256
        return UIGraphicsImageRenderer(size: CGSize(width: s, height: s)).image { ctx in
            let cg = ctx.cgContext
            let c = CGPoint(x: s / 2, y: s / 2)
            let halo = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [
                UIColor(red: 1, green: 0.93, blue: 0.80, alpha: 0.55).cgColor,
                UIColor(red: 1, green: 0.85, blue: 0.70, alpha: 0.12).cgColor,
                UIColor(red: 1, green: 0.85, blue: 0.70, alpha: 0).cgColor] as CFArray, locations: [0.12, 0.35, 1])!
            cg.drawRadialGradient(halo, startCenter: c, startRadius: 0, endCenter: c, endRadius: s / 2, options: [])
            let disc = CGRect(x: c.x - s * 0.11, y: c.y - s * 0.11, width: s * 0.22, height: s * 0.22)
            cg.setFillColor(UIColor(red: 1, green: 0.96, blue: 0.88, alpha: 1).cgColor)
            cg.fillEllipse(in: disc)
            cg.setFillColor(UIColor(red: 0.92, green: 0.86, blue: 0.78, alpha: 0.5).cgColor)
            cg.fillEllipse(in: CGRect(x: c.x - s * 0.04, y: c.y - s * 0.05, width: s * 0.05, height: s * 0.04))
            cg.fillEllipse(in: CGRect(x: c.x + s * 0.02, y: c.y + s * 0.01, width: s * 0.035, height: s * 0.03))
        }
    }()

    /// Foam at the shoreline fading through turquoise shallows to open water.
    static let shallows: UIImage = strip([
        (0.00, UIColor(white: 1, alpha: 0.0)),
        (0.04, UIColor(white: 1, alpha: 0.85)),
        (0.10, UIColor(red: 0.55, green: 0.92, blue: 0.86, alpha: 0.55)),
        (0.45, UIColor(red: 0.22, green: 0.58, blue: 0.70, alpha: 0.28)),
        (1.00, UIColor(red: 0.10, green: 0.30, blue: 0.50, alpha: 0.0))])

    /// The golden coastline of a finished island.
    static let goldCoast: UIImage = strip([
        (0.00, UIColor(white: 0, alpha: 0)),
        (0.30, UIColor(red: 1.0, green: 0.80, blue: 0.45, alpha: 1)),
        (0.50, UIColor(red: 1.0, green: 0.95, blue: 0.80, alpha: 1)),
        (0.70, UIColor(red: 1.0, green: 0.80, blue: 0.45, alpha: 1)),
        (1.00, UIColor(white: 0, alpha: 0))])

    /// The lighthouse beam, brightest at the lamp.
    static let beam: UIImage = strip([
        (0.0, UIColor(red: 1.0, green: 0.92, blue: 0.70, alpha: 0.9)),
        (0.25, UIColor(red: 1.0, green: 0.82, blue: 0.50, alpha: 0.45)),
        (1.0, UIColor(red: 0.0, green: 0.0, blue: 0.0, alpha: 0.0))])

    static let sky: UIImage? = Bundle.main.path(forResource: "sky", ofType: "jpg").flatMap(UIImage.init(contentsOfFile:))

    static func radial(size: CGFloat, stops: [(CGFloat, CGFloat)]) -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: size, height: size)).image { ctx in
            let colors = stops.map { UIColor(white: CGFloat($0.1), alpha: $0.1).cgColor } as CFArray
            let locations = stops.map { $0.0 }
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: locations)!
            let c = CGPoint(x: size / 2, y: size / 2)
            ctx.cgContext.drawRadialGradient(g, startCenter: c, startRadius: 0, endCenter: c, endRadius: size / 2, options: [])
        }
    }

    static func strip(_ stops: [(CGFloat, UIColor)], width: CGFloat = 256) -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: width, height: 4)).image { ctx in
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: stops.map { $0.1.cgColor } as CFArray, locations: stops.map { $0.0 })!
            ctx.cgContext.drawLinearGradient(g, start: .zero, end: CGPoint(x: width, y: 0), options: [])
        }
    }
}

// MARK: - Low-poly mesh building

/// Builds flat-shaded, vertex-coloured meshes: the hand-made, low-poly look of the chart.
struct MeshBuilder {
    private(set) var positions: [SCNVector3] = []
    private(set) var normals: [SCNVector3] = []
    private(set) var colors: [SIMD4<Float>] = []
    private(set) var uvs: [CGPoint] = []
    private(set) var indices: [UInt32] = []

    var isEmpty: Bool { indices.isEmpty }

    /// Adds a flat triangle. If `outwardFrom` is given, the face is turned to point away from it.
    mutating func triangle(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ c: SIMD3<Float>, color: SIMD4<Float>, upward: Bool = false, outwardFrom center: SIMD3<Float>? = nil) {
        var p = (a, b, c)
        var n = simd_normalize(simd_cross(b - a, c - a))
        if !n.x.isFinite { return }
        let flip: Bool = {
            if upward { return n.y < 0 }
            if let center { return simd_dot(n, (a + b + c) / 3 - center) < 0 }
            return false
        }()
        if flip { p = (a, c, b); n = -n }
        for v in [p.0, p.1, p.2] {
            indices.append(UInt32(positions.count))
            positions.append(SCNVector3(v.x, v.y, v.z))
            normals.append(SCNVector3(n.x, n.y, n.z))
            colors.append(color)
        }
    }

    /// Adds a smooth-shaded quad strip vertex (used for ribbons with texture coordinates).
    mutating func vertex(_ p: SIMD3<Float>, normal: SIMD3<Float>, uv: CGPoint, color: SIMD4<Float> = [1, 1, 1, 1]) -> UInt32 {
        positions.append(SCNVector3(p.x, p.y, p.z))
        normals.append(SCNVector3(normal.x, normal.y, normal.z))
        uvs.append(uv)
        colors.append(color)
        return UInt32(positions.count - 1)
    }

    mutating func index(_ a: UInt32, _ b: UInt32, _ c: UInt32) {
        indices.append(contentsOf: [a, b, c])
    }

    func geometry() -> SCNGeometry {
        var sources = [SCNGeometrySource(vertices: positions), SCNGeometrySource(normals: normals)]
        let stride = MemoryLayout<SIMD4<Float>>.stride
        let data = colors.withUnsafeBufferPointer { Data(buffer: $0) }
        sources.append(SCNGeometrySource(data: data, semantic: .color, vectorCount: colors.count,
                                         usesFloatComponents: true, componentsPerVector: 4,
                                         bytesPerComponent: MemoryLayout<Float>.size, dataOffset: 0, dataStride: stride))
        if !uvs.isEmpty { sources.append(SCNGeometrySource(textureCoordinates: uvs)) }
        let element = SCNGeometryElement(indices: indices, primitiveType: .triangles)
        return SCNGeometry(sources: sources, elements: [element])
    }
}

/// A small, repeatable random source so every island grows the same way each launch.
struct SeededRandom {
    private var state: UInt64
    init(_ seed: UInt64) { state = seed &* 6364136223846793005 &+ 1442695040888963407 }
    mutating func next() -> Float {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Float((state >> 33) & 0xFFFFFF) / Float(0xFFFFFF)
    }
    mutating func range(_ lo: Float, _ hi: Float) -> Float { lo + (hi - lo) * next() }
}

extension SCNVector3 {
    var vec: SIMD3<Float> { SIMD3(Float(x), Float(y), Float(z)) }
}

extension SCNAction {
    /// A slow, endless bob, like something resting on the water.
    static func bob(height: CGFloat, duration: TimeInterval) -> SCNAction {
        let up = SCNAction.moveBy(x: 0, y: height, z: 0, duration: duration / 2)
        up.timingMode = .easeInEaseOut
        let down = up.reversed()
        return .repeatForever(.sequence([up, down]))
    }

    static func rock(angle: CGFloat, duration: TimeInterval, axis: SCNVector3 = SCNVector3(0, 0, 1)) -> SCNAction {
        let a = SCNAction.rotate(by: angle, around: axis, duration: duration / 2)
        a.timingMode = .easeInEaseOut
        let b = SCNAction.rotate(by: -angle * 2, around: axis, duration: duration)
        b.timingMode = .easeInEaseOut
        let c = SCNAction.rotate(by: angle, around: axis, duration: duration / 2)
        c.timingMode = .easeInEaseOut
        return .repeatForever(.sequence([a, b, c]))
    }
}
