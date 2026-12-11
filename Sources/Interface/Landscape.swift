import SwiftUI

/// The same valley in three lighting conditions. All terrain is made once in unit
/// coordinates. Nothing schedules a redraw while the controls are at rest.
struct Landscape: View, Animatable {
    var light: Double
    var intensity: Double
    var animatableData: AnimatablePair<Double, Double> {
        get { .init(light, intensity) }
        set { light = newValue.first; intensity = newValue.second }
    }

    var body: some View {
        Canvas { context, size in
            guard size.width > 0, size.height > 0 else { return }
            let scale = max(size.width / 1000, size.height / 360)
            context.translateBy(x: (size.width - 1000 * scale) / 2, y: (size.height - 360 * scale) / 2)
            context.scaleBy(x: scale, y: scale)
            draw(in: &context)
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private func draw(in c: inout GraphicsContext) {
        let night = max(0, -light)
        let day = max(0, light)
        let amount = intensity.unit
        let sun = CGPoint(x: 618 + 84 * amount, y: 145 - 78 * amount + night * 14)
        let bounds = Path(CGRect(x: 0, y: 0, width: 1000, height: 360))
        func ink(_ dusk: Int, _ noon: Int, _ evening: Int) -> Color {
            let other = light < 0 ? evening : noon
            func channel(_ shift: Int) -> Double {
                let base = Double((dusk >> shift) & 255)
                let end = Double((other >> shift) & 255)
                return (base + (end - base) * abs(light)) / 255
            }
            return Color(red: channel(16), green: channel(8), blue: channel(0))
        }
        func gradient(_ colors: [Color], from start: Double, to end: Double) -> GraphicsContext.Shading {
            .linearGradient(Gradient(colors: colors), startPoint: .init(x: 0, y: start), endPoint: .init(x: 0, y: end))
        }

        let sky = ink(0x7677B5, 0x508EBF, 0x101539)
        let middle = ink(0xDD94A0, 0xA8CFDF, 0x343367)
        let glow = ink(0xFFBD86, 0xFFE6A6, 0x775790)
        let edge = ink(0xFFE1AC, 0xFFCE8D, 0xBC829C)
        c.fill(bounds, with: gradient([sky, middle, glow, edge], from: 0, to: 226))
        let radius = 39 + day * 12 + amount * 7 - night * 10
        let shine = ink(0xFFECC1, 0xFFFFDE, 0xC6D9FF)
        c.fill(bounds, with: .radialGradient(Gradient(colors: [shine.opacity(0.94 - night * 0.6),
            shine.opacity(0.3 - night * 0.24), shine.opacity(0)]), center: sun, startRadius: radius * 0.75,
            endRadius: 290 + 120 * amount))
        if night > 0 {
            c.fill(Terrain.stars, with: .color(Color.white.opacity(night * 0.83)))
        }
        c.fill(Terrain.clouds, with: .color(shine.opacity(0.32 - night * 0.24)))
        let disc = CGRect(x: sun.x - radius, y: sun.y - radius, width: radius * 2, height: radius * 2)
        c.fill(Path(ellipseIn: disc), with: .color(ink(0xFFF6CE, 0xFFFFEB, 0xECF2FF)))
        if night > 0 {
            var shadow = c
            shadow.clip(to: Path(ellipseIn: disc))
            let offset = disc.offsetBy(dx: -(2 - night * 1.4) * radius, dy: -radius * 0.51)
            shadow.fill(Path(ellipseIn: offset), with: .color(middle.opacity(night * 0.96)))
        }

        let haze = ink(0xC57F8B, 0xB49E9D, 0x645384)
        let far = ink(0x9B6582, 0x7F90A8, 0x423C73)
        let near = ink(0x55466A, 0x3B617E, 0x292957)
        let shore = ink(0x312F50, 0x203D5D, 0x1B2044)
        let front = ink(0x181C36, 0x122B42, 0x10142B)
        c.fill(Terrain.far, with: gradient([haze, edge.opacity(0.63)], from: 141, to: 260))
        c.fill(Terrain.range, with: gradient([far, haze], from: 90, to: 245))
        c.fill(Terrain.sunlit, with: .color(edge.opacity(0.46 - night * 0.31)))
        c.fill(Terrain.middle, with: gradient([near, far], from: 130, to: 258))
        c.fill(Terrain.foothill, with: gradient([shore, near], from: 159, to: 260))
        c.fill(Terrain.treeline, with: .color(shore))
        c.fill(Terrain.birds, with: .color(front.opacity(0.8 * (1 - night))))

        let lake = Path(CGRect(x: 0, y: 246, width: 1000, height: 114))
        c.fill(lake, with: gradient([edge, haze, near], from: 246, to: 367))
        c.fill(Terrain.ripples, with: .color(shine.opacity(0.32)))
        var reflection = c
        reflection.translateBy(x: sun.x, y: 246)
        reflection.fill(Terrain.reflection, with: .color(shine.opacity(0.87)))
        c.fill(Terrain.shoreline, with: .color(shore))
        c.fill(Terrain.leftForest, with: .color(front))
        c.fill(Terrain.rightForest, with: .color(front))
        c.fill(Terrain.foreground, with: .color(ink(0x101529, 0x0C2033, 0x080D20)))
    }
}

private enum Terrain {
    private struct Noise {
        var value: UInt64
        mutating func next() -> CGFloat {
            value = value &* 6364136223846793005 &+ 1442695040888963407
            return CGFloat((value >> 32) & 0xFFFF) / 65535
        }
    }

    private static func ridge(_ points: [(CGFloat, CGFloat)], roughness: CGFloat, seed: UInt64,
                              floor: CGFloat = 247) -> Path {
        var noise = Noise(value: seed)
        var path = Path()
        let first = points[0]
        path.move(to: CGPoint(x: first.0, y: first.1))
        func segment(_ a: CGPoint, _ b: CGPoint, _ jitter: CGFloat) {
            if b.x - a.x < 3 {
                path.addLine(to: b)
                return
            }
            let t = 0.4 + noise.next() * 0.2
            let mid = CGPoint(x: a.x + (b.x - a.x) * t,
                              y: a.y + (b.y - a.y) * t + (noise.next() - 0.5) * jitter)
            segment(a, mid, jitter * 0.62)
            segment(mid, b, jitter * 0.62)
        }
        for (a, b) in zip(points, points.dropFirst()) {
            segment(.init(x: a.0, y: a.1), .init(x: b.0, y: b.1), roughness)
        }
        path.addLine(to: CGPoint(x: points.last!.0, y: floor))
        path.addLine(to: CGPoint(x: first.0, y: floor))
        path.closeSubpath()
        return path
    }

    static let far = ridge([(0,110),(160,160),(274,133),(368,170),(455,135),(537,176),(602,155),
                            (659,176),(725,143),(802,165),(932,122),(1000,149)], roughness: 22, seed: 5)
    static let range = ridge([(0,139),(54,130),(100,156),(203,91),(243,126),(267,116),(325,166),
                              (364,146),(400,165),(427,160),(525,206),(557,196),(612,210),(677,194),
                              (712,173),(755,189),(837,126),(878,145),(919,116),(1000,149)], roughness: 15, seed: 174)
    static let sunlit: Path = {
        var path = Path()
        for points: [(Int,Int)] in [
            [(203,91),(181,119),(201,110),(214,122),(211,109),(231,119)],
            [(267,116),(247,139),(261,133),(274,141),(271,130),(291,139)],
            [(364,146),(353,161),(365,155),(385,162)],
            [(837,126),(814,152),(833,143),(845,152),(844,141),(864,143)],
            [(919,116),(893,141),(914,134),(911,139),(930,131),(945,132)]
        ] {
            path.addLines(points.map { CGPoint(x: $0.0, y: $0.1) })
            path.closeSubpath()
        }
        return path
    }()
    static let middle = ridge([(0,132),(85,169),(147,146),(232,196),(258,183),(360,210),(417,194),
                               (521,225),(640,234),(750,211),(793,214),(907,159),(1000,177)], roughness: 18, seed: 79)
    static let foothill = ridge([(0,170),(81,159),(206,206),(240,199),(318,218),(360,222),(460,242),
                                 (615,246),(768,231),(835,215),(906,216),(1000,185)], roughness: 9, seed: 451)
    static let treeline = forest([(0,192),(122,212),(235,228),(361,238),(480,246),(709,246),
                                  (862,229),(948,211),(1000,194)], height: 6, stride: 3, floor: 247, seed: 2)
    static let shoreline: Path = {
        var path = Path()
        path.addLines([CGPoint(x:0,y:230), .init(x:248,y:248), .init(x:342,y:251), .init(x:257,y:253),
                       .init(x:409,y:264), .init(x:468,y:268), .init(x:248,y:271), .init(x:0,y:292)])
        path.addLines([CGPoint(x:1000,y:229), .init(x:849,y:247), .init(x:770,y:252), .init(x:827,y:254),
                       .init(x:712,y:266), .init(x:865,y:268), .init(x:1000,y:297)])
        return path
    }()

    static let leftForest = forest([(0,167),(106,218),(183,234),(262,277),(340,285),(421,321),(482,343),(544,362)],
                                   height: 32, stride: 8, floor: 361, seed: 230)
    static let rightForest = forest([(728,362),(781,349),(806,339),(843,319),(882,310),(945,283),(1000,250)],
                                    height: 49, stride: 10, floor: 361, seed: 952)
    static let foreground: Path = {
        var path = forest([(0,207),(60,231),(149,290),(230,309),(308,347),(364,360)],
                          height: 55, stride: 13, floor: 361, seed: 319)
        path.addPath(forest([(871,360),(930,319),(1000,315)], height: 60, stride: 17, floor: 361, seed: 284))
        for (x,y,h) in [(36,280,167),(89,288,113),(133,305,151),(199,327,91),(968,360,182),(924,359,101)] {
            fir(&path, x: CGFloat(x), base: CGFloat(y), height: CGFloat(h))
        }
        return path
    }()

    private static func forest(_ points: [(CGFloat, CGFloat)], height: CGFloat, stride: CGFloat,
                               floor: CGFloat, seed: UInt64) -> Path {
        var path = ridge(points, roughness: height / 5, seed: seed, floor: floor)
        var noise = Noise(value: seed)
        for (a, b) in zip(points, points.dropFirst()) {
            var x = a.0
            while x < b.0 {
                let y = a.1 + (x - a.0) * (b.1 - a.1) / (b.0 - a.0)
                let h = height * (0.32 + noise.next()) * min(1, (floor - y) / 20)
                if h > 1 { fir(&path, x: x, base: y + h * 0.21, height: h) }
                x += stride * (0.58 + noise.next() * 0.8)
            }
        }
        return path
    }

    private static func fir(_ path: inout Path, x: CGFloat, base: CGFloat, height h: CGFloat) {
        let top = base - h
        path.move(to: CGPoint(x: x, y: top))
        let tiers = h < 12 ? 2 : 6
        for direction: CGFloat in [1, -1] {
            for index in 0..<tiers {
                let i = direction > 0 ? index : tiers - 1 - index
                let t = CGFloat(i + 1) / CGFloat(tiers)
                let y = top + h * (0.14 + 0.80 * t)
                let w = h * (0.034 + 0.14 * t) * direction
                let outside = CGPoint(x: x + w, y: y)
                let inside = CGPoint(x: x + w * 0.42, y: y - 0.05 * h)
                path.addLine(to: direction > 0 ? outside : inside)
                path.addLine(to: direction > 0 ? inside : outside)
            }
            if direction == 1 { path.addLine(to: .init(x: x, y: base)) }
        }
        path.closeSubpath()
    }

    static let ripples: Path = {
        var p = Path()
        var noise = Noise(value: 5)
        for _ in 0..<130 {
            let y = noise.next()
            p.addRect(.init(x: noise.next() * 1000, y: 247 + y * 112,
                            width: 6 + noise.next() * 65, height: 0.7 + y * 1.3))
        }
        return p
    }()
    static let reflection: Path = {
        var p = Path()
        var noise = Noise(value: 81)
        for i in 0..<42 {
            let t = CGFloat(i) / 42
            let w = (10 + 87 * noise.next()) * (1 - t * 0.86)
            p.addRoundedRect(in: CGRect(x: -w / 2 + (noise.next() - 0.5) * 55 * t,
                                        y: 2 + 110 * t, width: w, height: 0.8 + noise.next() * 2),
                             cornerSize: CGSize(width: 1, height: 1))
        }
        return p
    }()
    static let stars: Path = {
        var p = Path()
        var noise = Noise(value: 480)
        for _ in 0..<120 {
            let r = 0.5 + noise.next() * 2
            p.addEllipse(in: CGRect(x: noise.next() * 1000, y: noise.next() * 192, width: r, height: r))
        }
        return p
    }()
    static let clouds: Path = {
        var p = Path()
        for (x,y,w) in [(40,55,216),(314,97,96),(426,126,133),(755,70,181),(900,49,139),(535,45,79)] {
            let a = CGFloat(x), b = CGFloat(y), width = CGFloat(w)
            p.move(to: CGPoint(x: a, y: b))
            p.addCurve(to: CGPoint(x: a + width, y: b - 2),
                       control1: CGPoint(x: a + width * 0.35, y: b - 6),
                       control2: CGPoint(x: a + width * 0.55, y: b + 1))
            p.addLine(to: CGPoint(x: a + width * 0.36, y: b + 1))
            p.closeSubpath()
        }
        return p
    }()
    static let birds: Path = {
        var p = Path()
        for (x, y, w) in [(345,68,11),(378,51,14),(408,62,8),(315,80,6),(398,84,5)] {
            let a = CGFloat(x), b = CGFloat(y), span = CGFloat(w)
            p.move(to: .init(x: a - span, y: b - span * 0.40))
            p.addQuadCurve(to: .init(x: a, y: b), control: .init(x: a - 2, y: b - 2))
            p.addQuadCurve(to: .init(x: a + span, y: b - span * 0.24), control: .init(x: a + 1, y: b - 2))
            p.addQuadCurve(to: .init(x: a, y: b + span * 0.19), control: .init(x: a + 2, y: b - 1))
            p.closeSubpath()
        }
        return p
    }()
}
