import SceneKit
import simd

/// A slow, breathing sea at dusk. Waves are summed sines on the GPU; the sea reflects the
/// dusk sky at grazing angles and melts into the horizon colour far away.
enum Ocean {

    static func make() -> SCNNode {
        let geometry = grid(segments: 220, inner: 70, outer: 520)
        let m = SCNMaterial()
        m.lightingModel = .blinn
        m.diffuse.contents = UIColor(red: 0.04, green: 0.10, blue: 0.22, alpha: 1)
        m.specular.contents = UIColor(red: 0.95, green: 0.92, blue: 1.0, alpha: 1)
        m.shininess = 90
        m.shaderModifiers = [.geometry: geometryModifier, .surface: surfaceModifier]
        geometry.materials = [m]
        let n = SCNNode(geometry: geometry)
        n.name = "ocean"
        n.castsShadow = false
        return n
    }

    /// A square grid that is fine near the islands and stretches out towards the horizon.
    static func grid(segments: Int, inner: Float, outer: Float) -> SCNGeometry {
        func map(_ s: Float) -> Float {
            let a = abs(s)
            let fine: Float = 0.62
            let d = a <= fine ? a / fine * inner : inner + pow((a - fine) / (1 - fine), 2.2) * (outer - inner)
            return s < 0 ? -d : d
        }
        var positions: [SCNVector3] = []
        var normals: [SCNVector3] = []
        var indices: [UInt32] = []
        positions.reserveCapacity((segments + 1) * (segments + 1))
        for j in 0...segments {
            for i in 0...segments {
                let u = Float(i) / Float(segments) * 2 - 1
                let v = Float(j) / Float(segments) * 2 - 1
                positions.append(SCNVector3(map(u), 0, map(v)))
                normals.append(SCNVector3(0, 1, 0))
            }
        }
        let row = UInt32(segments + 1)
        for j in 0..<UInt32(segments) {
            for i in 0..<UInt32(segments) {
                let a = j * row + i, b = a + 1, c = a + row, d = c + 1
                indices.append(contentsOf: [a, c, b, b, c, d])
            }
        }
        let element = SCNGeometryElement(indices: indices, primitiveType: .triangles)
        return SCNGeometry(sources: [SCNGeometrySource(vertices: positions), SCNGeometrySource(normals: normals)], elements: [element])
    }

    static let geometryModifier = """
    float tl_t = scn_frame.time;
    float3 tl_p = _geometry.position.xyz;
    float tl_d = length(tl_p.xz);
    float tl_att = 1.0 - smoothstep(60.0, 150.0, tl_d);
    float tl_h = 0.0;
    float tl_dx = 0.0;
    float tl_dz = 0.0;

    float2 tl_dir1 = normalize(float2(0.8, 0.6));
    float tl_ph1 = dot(tl_dir1, tl_p.xz) * 0.42 + tl_t * 0.85;
    tl_h += 0.16 * sin(tl_ph1);
    tl_dx += 0.16 * 0.42 * tl_dir1.x * cos(tl_ph1);
    tl_dz += 0.16 * 0.42 * tl_dir1.y * cos(tl_ph1);

    float2 tl_dir2 = normalize(float2(-0.5, 0.9));
    float tl_ph2 = dot(tl_dir2, tl_p.xz) * 0.71 + tl_t * 1.15;
    tl_h += 0.08 * sin(tl_ph2);
    tl_dx += 0.08 * 0.71 * tl_dir2.x * cos(tl_ph2);
    tl_dz += 0.08 * 0.71 * tl_dir2.y * cos(tl_ph2);

    float2 tl_dir3 = normalize(float2(0.2, -1.0));
    float tl_ph3 = dot(tl_dir3, tl_p.xz) * 1.37 + tl_t * 1.6;
    tl_h += 0.035 * sin(tl_ph3);
    tl_dx += 0.035 * 1.37 * tl_dir3.x * cos(tl_ph3);
    tl_dz += 0.035 * 1.37 * tl_dir3.y * cos(tl_ph3);

    float2 tl_dir4 = normalize(float2(-1.0, -0.3));
    float tl_ph4 = dot(tl_dir4, tl_p.xz) * 2.3 + tl_t * 2.1;
    tl_h += 0.015 * sin(tl_ph4);
    tl_dx += 0.015 * 2.3 * tl_dir4.x * cos(tl_ph4);
    tl_dz += 0.015 * 2.3 * tl_dir4.y * cos(tl_ph4);

    _geometry.position.y += tl_h * tl_att;
    _geometry.normal = normalize(float3(-tl_dx * tl_att, 1.0, -tl_dz * tl_att));
    """

    static let surfaceModifier = """
    float3 tl_n = normalize(_surface.normal);
    float3 tl_v = normalize(_surface.view);
    float tl_fres = pow(1.0 - clamp(dot(tl_n, tl_v), 0.0, 1.0), 4.0);
    float tl_dist = length(_surface.position.xyz);
    float tl_fog = smoothstep(45.0, 240.0, tl_dist);

    float3 tl_deep = float3(0.025, 0.060, 0.150);
    float3 tl_sky = float3(0.46, 0.33, 0.50);
    float3 tl_horizon = float3(0.78, 0.50, 0.46);

    float3 tl_reflect = mix(tl_deep * 0.4, tl_sky, clamp(tl_fres * 1.1, 0.0, 1.0));
    _surface.diffuse = float4(tl_deep * (1.0 - tl_fog), 1.0);
    _surface.emission = float4(mix(tl_reflect * 0.55, tl_horizon, tl_fog), 1.0);
    _surface.specular = _surface.specular * (1.0 - tl_fog * 0.85);
    """
}

/// The shape of one island: an irregular coast, a gentle rise, and a few hills of its own.
struct IslandShape {
    let id: IslandID
    let radius: Float
    let peak: Float
    private var harmonics: [(k: Float, amp: Float, phase: Float)] = []
    private var bumps: [(p: SIMD2<Float>, h: Float, w: Float)] = []
    static let floor: Float = 0.45

    init(_ id: IslandID) {
        self.id = id
        radius = id.radius
        peak = id.peak
        var rng = SeededRandom(id.seed)
        for k in 2...6 {
            harmonics.append((Float(k), rng.range(0.03, 0.11) / Float(k) * 2.2, rng.range(0, .pi * 2)))
        }
        let count = id == .farShore ? 3 : 2
        for _ in 0..<count {
            let a = rng.range(0, .pi * 2), r = rng.range(0.1, 0.45) * radius
            bumps.append((SIMD2(cos(a) * r, sin(a) * r), rng.range(0.25, 0.7) * peak, rng.range(0.25, 0.45) * radius))
        }
    }

    func coastScale(_ theta: Float) -> Float {
        harmonics.reduce(1) { $0 + $1.amp * sin($1.k * theta + $1.phase) }
    }

    func height(_ p: SIMD2<Float>) -> Float {
        let r = simd_length(p)
        let theta = atan2(p.y, p.x)
        let u = r / (radius * coastScale(theta))
        let base = max(0, 1 - u * u)
        var h = peak * pow(base, 1.15)
        for b in bumps {
            let d = simd_length(p - b.p)
            h += b.h * exp(-(d * d) / (b.w * b.w)) * base
        }
        return h - Self.floor
    }

    /// Where the land meets the sea along a bearing.
    func coastRadius(_ theta: Float) -> Float {
        var lo: Float = 0, hi = radius * coastScale(theta) * 1.05
        let dir = SIMD2(cos(theta), sin(theta))
        for _ in 0..<18 {
            let mid = (lo + hi) / 2
            if height(dir * mid) > 0.01 { lo = mid } else { hi = mid }
        }
        return lo
    }

    func surface(at p: SIMD2<Float>) -> SIMD3<Float> { SIMD3(p.x, height(p), p.y) }
}

enum IslandBuilder {

    /// Faceted terrain coloured by height: wet sand, beach, the island's own grass, and rock.
    static func terrain(_ shape: IslandShape) -> SCNNode {
        var mesh = MeshBuilder()
        var rng = SeededRandom(shape.id.seed &+ 999)
        let rings = 15, segments = 60
        var grid: [[SIMD3<Float>]] = []
        for i in 0...rings {
            let u = Float(i) / Float(rings) * 1.16
            var ring: [SIMD3<Float>] = []
            for s in 0..<segments {
                let theta = Float(s) / Float(segments) * .pi * 2 + (i % 2 == 0 ? 0 : .pi / Float(segments))
                let r = u * shape.radius * shape.coastScale(theta)
                let jitter: Float = i == 0 ? 0 : rng.range(-0.05, 0.05)
                let p = SIMD2(cos(theta), sin(theta)) * (r + jitter)
                var v = shape.surface(at: p)
                if i == rings { v.y = -Self.skirtDepth }
                ring.append(v)
            }
            grid.append(ring)
        }
        let grass = shape.id.grass
        func color(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ c: SIMD3<Float>) -> SIMD4<Float> {
            let y = (a.y + b.y + c.y) / 3
            let n = simd_normalize(simd_cross(b - a, c - a))
            let slope = abs(n.y)
            let wobble = rng.range(-0.035, 0.035)
            var col: SIMD3<Float>
            if y < -0.08 { col = [0.42, 0.44, 0.40] }
            else if y < 0.16 { col = [0.88, 0.78, 0.58] }
            else if slope < 0.72 { col = [0.50, 0.48, 0.50] }
            else if y > shape.peak * 0.78 && shape.peak > 2.5 { col = [0.80, 0.80, 0.86] }
            else if y > shape.peak * 0.62 { col = grass * 0.82 + SIMD3<Float>(0.06, 0.05, 0.08) }
            else { col = grass }
            col += SIMD3(repeating: wobble)
            return SIMD4(col, 1)
        }
        for i in 0..<rings {
            let inner = grid[i], outer = grid[i + 1]
            for s in 0..<segments {
                let s2 = (s + 1) % segments
                if i == 0 {
                    let centre = shape.surface(at: .zero)
                    let a = centre, b = outer[s], c = outer[s2]
                    mesh.triangle(a, b, c, color: color(a, b, c), upward: true)
                } else {
                    let a = inner[s], b = inner[s2], c = outer[s], d = outer[s2]
                    if i % 2 == 0 {
                        mesh.triangle(a, c, d, color: color(a, c, d), upward: true)
                        mesh.triangle(a, d, b, color: color(a, d, b), upward: true)
                    } else {
                        mesh.triangle(a, c, b, color: color(a, c, b), upward: true)
                        mesh.triangle(b, c, d, color: color(b, c, d), upward: true)
                    }
                }
            }
        }
        let geometry = mesh.geometry()
        let m = SCNMaterial()
        m.lightingModel = .lambert
        m.diffuse.contents = UIColor.white
        geometry.materials = [m]
        let n = SCNNode(geometry: geometry)
        n.name = "terrain"
        n.castsShadow = true
        return n
    }

    static let skirtDepth: Float = 1.2

    /// A ribbon that follows the coastline, from `from`× to `to`× the coast radius.
    static func coastRibbon(_ shape: IslandShape, from: Float, to: Float, y: Float, segments: Int = 96) -> SCNGeometry {
        var mesh = MeshBuilder()
        var previous: (UInt32, UInt32)?
        var first: (UInt32, UInt32)?
        for s in 0...segments {
            let theta = Float(s) / Float(segments) * .pi * 2
            let rc = shape.coastRadius(theta)
            let dir = SIMD2(cos(theta), sin(theta))
            let a = dir * rc * from, b = dir * rc * to
            let i0 = mesh.vertex(SIMD3(a.x, y, a.y), normal: [0, 1, 0], uv: CGPoint(x: 0, y: CGFloat(s) / CGFloat(segments)))
            let i1 = mesh.vertex(SIMD3(b.x, y, b.y), normal: [0, 1, 0], uv: CGPoint(x: 1, y: CGFloat(s) / CGFloat(segments)))
            if let p = previous {
                mesh.index(p.0, i0, p.1)
                mesh.index(p.1, i0, i1)
            }
            if first == nil { first = (i0, i1) }
            previous = (i0, i1)
        }
        return mesh.geometry()
    }

    static func shallows(_ shape: IslandShape) -> SCNNode {
        let g = coastRibbon(shape, from: 0.94, to: 1.55, y: 0.11)
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.diffuse.contents = WorldTextures.shallows
        m.diffuse.wrapT = .repeat
        m.writesToDepthBuffer = false
        m.isDoubleSided = true
        m.blendMode = .alpha
        g.materials = [m]
        let n = SCNNode(geometry: g)
        n.name = "shallows"
        n.castsShadow = false
        n.renderingOrder = 5
        n.runAction(.repeatForever(.sequence([.fadeOpacity(to: 0.7, duration: 2.6), .fadeOpacity(to: 1.0, duration: 2.6)])))
        return n
    }

    static func goldCoast(_ shape: IslandShape) -> SCNNode {
        let g = coastRibbon(shape, from: 0.98, to: 1.16, y: 0.16)
        g.materials = [glowMaterial(WorldTextures.goldCoast, tint: WorldColor.gold, intensity: 1.6)]
        let n = SCNNode(geometry: g)
        n.name = "goldCoast"
        n.opacity = 0
        n.castsShadow = false
        n.renderingOrder = 6
        return n
    }
}
