import SwiftUI

/// The first window's drawing: a city with one lit pharmacy cross, the web's
/// `components/Skyline.tsx`, point for point, in the sky's colours. Decorative: hidden from VoiceOver.
struct Skyline: View {
    let sky: Sky

    private typealias Point = (Double, Double)

    var body: some View {
        Canvas { context, size in
            // Fills its frame as a covering picture does, with the pharmacy, 66 % across, kept in view.
            let scale = max(size.width / 1600, size.height / 560)
            context.translateBy(x: (size.width - 1600 * scale) * 0.66, y: size.height - 560 * scale)
            context.scaleBy(x: scale, y: scale)
            draw(&context)
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private func draw(_ context: inout GraphicsContext) {
        let far = Color(rgb: sky.far), near = Color(rgb: sky.near)
        func window(_ index: Int) -> Color {
            let group = Self.groups[index % Self.groups.count]
            return Color(rgb: group <= 3 ? sky.lit[group - 1] : sky.off)
        }

        for shape in Self.far { context.fill(Self.path(shape), with: .color(far)) }
        for (index, at) in Self.farWindows.enumerated() {
            context.fill(Path(CGRect(x: at.0, y: at.1, width: 6, height: 8)), with: .color(window(index).opacity(0.55)))
        }
        for shape in Self.near { context.fill(Self.path(shape), with: .color(near)) }
        for ledge in Self.ledges { context.fill(Path(CGRect(x: ledge.0, y: ledge.1, width: ledge.2, height: 7)), with: .color(near)) }
        for (index, at) in Self.nearWindows.enumerated() {
            context.fill(Path(roundedRect: CGRect(x: at.0, y: at.1, width: 10, height: 14), cornerRadius: 1), with: .color(window(index + 7).opacity(at.2)))
        }
        for at in Self.shopfronts {
            context.fill(Path(roundedRect: CGRect(x: at.0, y: at.1, width: 70, height: 32), cornerRadius: 1), with: .color(Color(rgb: sky.lit[1]).opacity(0.5)))
        }

        // The pharmacy: always open, always lit.
        spill(&context, centre: CGPoint(x: 991, y: 526), rx: 210, ry: 26)
        let shop = Gradient(colors: [Color(rgb: 0xEFFFF8), Color(rgb: 0x9FE9CC)])
        context.fill(Path(roundedRect: CGRect(x: 898, y: 470, width: 146, height: 44), cornerRadius: 2), with: .linearGradient(shop, startPoint: CGPoint(x: 0, y: 470), endPoint: CGPoint(x: 0, y: 514)))
        for x in [950.0, 994] { context.fill(Path(CGRect(x: x, y: 470, width: 2, height: 44)), with: .color(Palette.navy.opacity(0.5))) }
        let glow = Gradient(stops: [
            .init(color: Palette.lit.opacity(0.62 * sky.glow), location: 0),
            .init(color: Palette.lit.opacity(0.2 * sky.glow), location: 0.35),
            .init(color: Palette.lit.opacity(0), location: 1),
        ])
        context.fill(Path(ellipseIn: CGRect(x: 868, y: 150, width: 460, height: 460)), with: .radialGradient(glow, center: CGPoint(x: 1098, y: 380), startRadius: 0, endRadius: 230))
        context.fill(Path(CGRect(x: 1056, y: 375, width: 14, height: 6)), with: .color(Palette.navy))
        let sign = Path(roundedRect: CGRect(x: 1068, y: 350, width: 60, height: 60), cornerRadius: 11)
        context.fill(sign, with: .color(Palette.navy))
        context.stroke(sign, with: .color(Palette.lit.opacity(0.5)), lineWidth: 1.6)
        let cross = Self.path(Self.cross)
        context.drawLayer { layer in
            layer.addFilter(.blur(radius: 7))
            layer.fill(cross, with: .color(Palette.lit))
        }
        context.fill(cross, with: .color(Palette.litCore))
        context.stroke(cross, with: .color(Palette.lit), style: StrokeStyle(lineWidth: 1.6, lineJoin: .round))

        context.fill(Path(CGRect(x: 0, y: 519, width: 1600, height: 42)), with: .color(Palette.navy))
        spill(&context, centre: CGPoint(x: 991, y: 528), rx: 190, ry: 16)
        context.fill(Path(CGRect(x: 0, y: 521, width: 1600, height: 1)), with: .color(Color(rgb: 0x22385F)))
    }

    /// The shop window's light on the street.
    private func spill(_ context: inout GraphicsContext, centre: CGPoint, rx: CGFloat, ry: CGFloat) {
        let light = Gradient(colors: [Color(rgb: 0x7CEBC3).opacity(0.45 * sky.glow), Color(rgb: 0x7CEBC3).opacity(0)])
        context.drawLayer { layer in
            layer.translateBy(x: centre.x, y: centre.y)
            layer.scaleBy(x: 1, y: ry / rx)
            layer.fill(Path(ellipseIn: CGRect(x: -rx, y: -rx, width: 2 * rx, height: 2 * rx)), with: .radialGradient(light, center: .zero, startRadius: 0, endRadius: rx))
        }
    }

    private static func path(_ points: [Point]) -> Path {
        var path = Path()
        path.addLines(points.map { CGPoint(x: $0.0, y: $0.1) })
        path.closeSubpath()
        return path
    }

    /// Which group a window belongs to: 1 is lit all night, 2 from morning to late evening, 3 in the evening, 4 never.
    private static let groups = [3, 1, 3, 2, 4, 3, 2, 3, 1, 3, 4, 2, 3, 3, 2, 4, 3, 1, 2, 3]

    private static let cross: [Point] = [
        (1091.2, 360), (1104.8, 360), (1104.8, 373.2), (1118, 373.2), (1118, 386.8), (1104.8, 386.8),
        (1104.8, 400), (1091.2, 400), (1091.2, 386.8), (1078, 386.8), (1078, 373.2), (1091.2, 373.2),
    ]

    private static let far: [[Point]] = [
        [(-30, 520), (-30, 317), (17, 317), (17, 247), (26, 215), (35, 247), (35, 317), (82, 317), (82, 520)],
        [(83, 520), (83, 357), (130, 323), (176, 357), (176, 520)],
        [(170, 520), (170, 273), (206, 273), (206, 203), (216, 171), (224, 203), (224, 273), (261, 273), (261, 520)],
        [(256, 520), (256, 269), (363, 269), (363, 520)],
        [(367, 520), (367, 303), (409, 269), (451, 303), (451, 520)],
        [(453, 520), (453, 246), (514, 246), (514, 520)],
        [(513, 520), (513, 328), (570, 328), (570, 520)],
        [(570, 520), (570, 303), (616, 303), (616, 233), (624, 201), (634, 233), (634, 303), (679, 303), (679, 520)],
        [(673, 520), (673, 288), (723, 288), (723, 520)],
        [(721, 520), (721, 301), (761, 267), (801, 301), (801, 520)],
        [(795, 520), (795, 310), (846, 310), (846, 520)],
        [(843, 520), (843, 281), (892, 281), (892, 520)],
        [(892, 520), (892, 364), (954, 364), (954, 520)],
        [(957, 520), (957, 305), (1031, 305), (1031, 520)],
        [(1032, 520), (1032, 272), (1070, 272), (1070, 202), (1080, 170), (1088, 202), (1088, 272), (1127, 272), (1127, 520)],
        [(1130, 520), (1130, 273), (1183, 273), (1183, 520)],
        [(1180, 520), (1180, 251), (1276, 251), (1276, 520)],
        [(1280, 520), (1280, 307), (1333, 307), (1333, 520)],
        [(1331, 520), (1331, 355), (1408, 355), (1408, 520)],
        [(1409, 520), (1409, 332), (1480, 332), (1480, 520)],
        [(1476, 520), (1476, 342), (1506, 308), (1535, 342), (1535, 520)],
        [(1537, 520), (1537, 308), (1589, 274), (1641, 308), (1641, 520)],
    ]

    private static let near: [[Point]] = [
        [(-20, 520), (-20, 382), (123, 382), (123, 520)],
        [(128, 520), (128, 426), (161, 426), (161, 396), (221, 396), (221, 520)],
        [(223, 520), (223, 317), (340, 317), (340, 520)],
        [(340, 520), (340, 312), (434, 312), (434, 520)],
        [(437, 520), (437, 367), (508, 319), (579, 367), (579, 520)],
        [(581, 520), (581, 401), (693, 401), (693, 520)],
        [(698, 520), (698, 401), (861, 401), (861, 520)],
        [(867, 520), (867, 392), (884, 392), (884, 520)],
        [(884, 520), (884, 284), (1058, 284), (1058, 520)],
        [(1058, 520), (1058, 344), (1136, 296), (1215, 344), (1215, 520)],
        [(1215, 520), (1215, 372), (1382, 372), (1382, 520)],
        [(1384, 520), (1384, 429), (1440, 429), (1440, 399), (1544, 399), (1544, 520)],
        [(1549, 520), (1549, 362), (1594, 314), (1638, 362), (1638, 520)],
    ]

    private static let farWindows: [Point] = [
        (-7, 429), (-14, 374), (135, 403), (100, 381), (229, 291), (331, 380), (282, 354), (419, 343), (426, 331),
        (472, 281), (481, 301), (540, 364), (532, 362), (522, 358), (660, 402), (744, 322), (932, 445), (937, 435),
        (914, 412), (1074, 325), (1107, 394), (1081, 383), (1341, 408), (1377, 390), (1382, 439), (1620, 343), (1591, 405),
    ]

    /// With the strength of each one's light.
    private static let nearWindows: [(Double, Double, Double)] = [
        (10, 412, 0.92), (182, 426, 0.92), (300, 347, 0.78), (300, 377, 0.6), (252, 437, 0.6), (276, 437, 0.92),
        (467, 371, 0.6), (822, 431, 0.92), (954, 314, 0.6), (978, 314, 0.6), (1002, 314, 0.6), (906, 404, 0.92),
        (1002, 404, 0.92), (978, 434, 0.6), (1002, 434, 0.78), (1108, 348, 0.92), (1180, 348, 0.6), (1132, 438, 0.6),
        (1246, 402, 0.92), (1270, 402, 0.92), (1318, 402, 0.92), (1342, 432, 0.6), (1576, 396, 0.92), (1576, 426, 0.92),
    ]

    private static let ledges: [(Double, Double, Double)] = [
        (-23, 376, 149), (220, 311, 123), (337, 306, 100), (578, 395, 118), (695, 395, 169), (864, 386, 23), (881, 278, 180), (1212, 366, 173),
    ]

    private static let shopfronts: [Point] = [(714, 480), (1231, 480)]
}
