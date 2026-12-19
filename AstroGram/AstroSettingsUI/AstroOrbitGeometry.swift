import Foundation

/// A small, deterministic 3D scene in model units. X points right, Y down, Z
/// toward the camera. The model never reads UIKit, wall time or hardware state.
enum AstroOrbitGeometry {
    static let homeAngle = 0.30

    struct Point: Equatable {
        let x: Double
        let y: Double
    }

    private struct Vertex {
        let x: Double
        let y: Double
        let z: Double

        init(_ x: Double, _ y: Double, _ z: Double) { self.x = x; self.y = y; self.z = z }
        static func - (a: Self, b: Self) -> Self { .init(a.x - b.x, a.y - b.y, a.z - b.z) }
        func dot(_ v: Self) -> Double { x * v.x + y * v.y + z * v.z }
        func cross(_ v: Self) -> Self { .init(y*v.z - z*v.y, z*v.x - x*v.z, x*v.y - y*v.x) }
        var normal: Self {
            let length = max(0.0001, sqrt(dot(self)))
            return .init(x / length, y / length, z / length)
        }
        func yaw(_ c: Double, _ s: Double) -> Self { .init(x*c + z*s, y, -x*s + z*c) }
        func roll(_ c: Double, _ s: Double) -> Self { .init(x*c - y*s, x*s + y*c, z) }
        var projected: Point {
            // Fixed focal length, with all vertices strictly inside a sphere of radius 60.
            let scale = 210.0 / (210.0 - z)
            return .init(x: 66.0 + x * scale, y: 48.0 + y * scale)
        }
    }

    enum Material: Equatable { case crystal, ring, moon }

    struct Face: Equatable {
        let id: Int
        let material: Material
        let depth: Double
        let shade: Double
        let points: [Point]
    }

    private static let light = Vertex(-0.55, -0.75, 0.70).normal
    private static let camera = Vertex(0, 0, 210)
    private static let rim: [Vertex] = (0..<5).map { index in
        let t = Double(index) * 2 * .pi / 5 + 0.19
        return Vertex(26 * cos(t), -4 + 3 * sin(t + 0.4), 22 * sin(t))
    }
    private static let ringSteps = 44
    private static let circle: [(Double, Double)] = (0..<ringSteps).map { i in
        let t = 2 * Double.pi * Double(i) / Double(ringSteps)
        return (cos(t), sin(t))
    }

    static func frame(angle: Double) -> [Face] {
        let t = angle.isFinite ? angle.truncatingRemainder(dividingBy: 2 * .pi) : homeAngle
        let c = cos(t), s = sin(t)
        func crystal(_ v: Vertex) -> Vertex {
            v.yaw(c, s).roll(0.988771078, 0.149438132)
        }
        let belt = rim.map(crystal)
        let top = crystal(Vertex(1, -38, -1))
        let tip = crystal(Vertex(-2, 39, 3))
        var faces: [Face] = []
        faces.reserveCapacity(ringSteps + 8)
        func insertFacet(_ a: Vertex, _ b: Vertex, _ c: Vertex, id: Int) {
            let center = Vertex((a.x+b.x+c.x)/3, (a.y+b.y+c.y)/3, (a.z+b.z+c.z)/3)
            let n = (b-a).cross(c-a).normal
            guard n.dot(camera - center) > 0 else { return }
            faces.append(Face(id: id, material: .crystal, depth: center.z, shade: max(0, n.dot(light)), points: [a.projected, b.projected, c.projected]))
        }
        for i in belt.indices {
            let next = belt[(i+1) % belt.count]
            insertFacet(top, belt[i], next, id: i)
            insertFacet(tip, next, belt[i], id: i + belt.count)
        }

        // Tilted band and satellite occupy the same world as the crystal. A small
        // precession preserves the recognisable silhouette over a full revolution.
        let precession = 0.14 * sin(t)
        let rc = cos(precession), rs = sin(precession)
        func ring(_ u: Double, _ v: Double, _ r: Double) -> Vertex {
            Vertex(r*u, r*v*0.29, r*v*0.95702665).roll(0.920505, -0.390731).yaw(rc, rs)
        }
        let outer = circle.map { ring($0.0, $0.1, 55) }
        let inner = circle.map { ring($0.0, $0.1, 51.8) }
        for i in circle.indices {
            let j = (i + 1) % circle.count
            let a = outer[i], b = outer[j], c = inner[j], d = inner[i]
            let depth = (a.z + b.z + c.z + d.z) / 4
            faces.append(Face(id: 20 + i, material: .ring, depth: depth, shade: (depth + 56) / 112, points: [a.projected, b.projected, c.projected, d.projected]))
        }
        let moon = ring(cos(t + 0.65), sin(t + 0.65), 57)
        let center = moon.projected
        let radius = 2.45 * 210 / (210 - moon.z)
        let edge = (0..<10).map { i -> Point in
            let a = 2 * Double.pi * Double(i) / 10
            return .init(x: center.x + radius * cos(a), y: center.y + radius * sin(a))
        }
        faces.append(Face(id: 100, material: .moon, depth: moon.z, shade: 1, points: edge))
        faces.sort { $0.depth == $1.depth ? $0.id < $1.id : $0.depth < $1.depth }
        return faces
    }

    /// Palette shared by the device renderer and geometry previews. Quantization
    /// allows the view to reuse a small set of UIColors on every frame.
    static func palette(_ material: Material, shade: Double, dark: Bool) -> UInt32 {
        let low: UInt32, high: UInt32
        switch material {
        case .crystal:
            low = dark ? 0x42639A : 0x284C78
            high = dark ? 0xCDFAFF : 0x97DDEA
        case .ring:
            low = dark ? 0x6683AC : 0x7288A6
            high = dark ? 0xDAEFFF : 0x315778
        case .moon: return dark ? 0xE2F3FF : 0x3677A3
        }
        let factor = (min(1.0, max(0.0, shade)) * 20).rounded() / 20
        func channel(_ shift: UInt32) -> UInt32 {
            let a = Double((low >> shift) & 255), b = Double((high >> shift) & 255)
            return UInt32((a + (b - a) * factor).rounded()) << shift
        }
        return channel(16) | channel(8) | channel(0)
    }
}

struct AstroOrbitClock {
    private(set) var angle = AstroOrbitGeometry.homeAngle
    private var lastTime: Double?

    mutating func pause() { self.lastTime = nil }

    mutating func advance(_ time: Double) -> Bool {
        guard time.isFinite else { self.pause(); return false }
        let last = self.lastTime
        self.lastTime = time
        guard let last, time > last else { return false }
        let dt = min(0.10, time - last)
        self.angle = (self.angle + dt * 2 * .pi / 16).truncatingRemainder(dividingBy: 2 * .pi)
        return true
    }
}
