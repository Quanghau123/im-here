import SwiftUI

/// Vector artwork in the same 64 × 60 coordinate space as Đốm and Mây.
struct CompanionArtwork {
    let kind: Companion
    let sky: Sky
    let mood: CompanionMood
    let hasCrown: Bool
    let isPerched: Bool

    var tilt: Double { kind == .panda && mood == .joy && !hasCrown ? -11 : 0 }

    private var dark: Bool { sky.isDark }
    private var ink: Color { sky.companionFeature }

    func draw(in context: GraphicsContext, size: CGSize) {
        let art = Drawing(context, size: size)
        switch kind {
        case .sparrow: sparrow(art)
        case .cat: cat(art)
        case .panda: panda(art)
        case .off, .dom, .cloud: break
        }
    }

    func drawEyes(in context: GraphicsContext, size: CGSize) {
        let art = Drawing(context, size: size)
        switch kind {
        case .sparrow: sparrowEyes(art)
        case .cat: catEyes(art)
        case .panda: pandaEyes(art)
        case .off, .dom, .cloud: break
        }
    }

    private func color(_ day: UInt32, _ night: UInt32) -> Color {
        Sky.rgb(dark ? night : day)
    }

    private func crown(_ art: Drawing, scale: CGFloat = 1, bottom: CGFloat) {
        guard hasCrown else { return }
        let frame = CGRect(x: 32 * (1 - scale), y: bottom - 13.5 * scale, width: 64 * scale, height: 60 * scale)
        art.fill(CompanionCrownShape().path(in: frame), Sky.companionCrownFill, stroke: Sky.companionCrownStroke, width: 1.2)
    }

    private func sparrow(_ art: Drawing) {
        let top = sky == .dusk ? Sky.rgb(0xFFF5F8) : color(0xFFF2F6, 0xFFEBF1)
        let bottom = color(0xF3AAC2, 0xE49AB4)
        let rim = sky == .dusk
            ? Sky.rgb(0xA63D63).opacity(0.46)
            : color(0xB54A70, 0xFFDCE8).opacity(dark ? 0.50 : 0.40)
        let wingAngle: Double = switch mood {
        case .waiting: 0
        case .happy: 12
        case .joy: 30
        case .sleeping: -5
        }
        let wing = figure(from: (14.8, 32.8)) {
            $0.cubic((10.6, 42.2), (10, 34), (8.6, 38.8))
            $0.cubic((16, 40.5), (12.2, 44.5), (15.6, 43.4))
        }.rotated(wingAngle, around: (14.8, 34))
        for shape in [wing, wing.mirrored] {
            art.gradient(shape, color(0xFAD1DF, 0xF4BED1), color(0xE892B0, 0xD67E9E), stroke: rim, width: 1.4)
        }

        var body = figure(from: (13.5, 35.8)) {
            $0.cubic((32, 16.5), (13.5, 23.8), (21.5, 16.5))
            $0.cubic((50.5, 35.8), (42.5, 16.5), (50.5, 23.8))
            $0.cubic((32, 51.8), (50.5, 45.8), (42.8, 51.8))
            $0.cubic((13.5, 35.8), (21.2, 51.8), (13.5, 45.8))
        }
        if !hasCrown {
            let tuft = figure(from: (28.6, 17.5)) {
                $0.cubic((34.2, 9.4), (28.4, 12), (31.4, 8.6))
                $0.cubic((34.4, 14.2), (35.5, 9.8), (35, 12.4))
                $0.cubic((39.2, 13.2), (36.2, 12.2), (38.6, 11.8))
                $0.cubic((35.8, 18), (39.8, 14.6), (37.8, 17.2))
            }
            body = body.union(tuft)
        }
        crown(art, bottom: 17.1)
        art.gradient(body, top, bottom, stroke: rim, width: 1.5)
        art.fill(oval(32, 43.5, 21.6, 13), color(0xFFFFFF, 0xFFF5F8).opacity(dark ? 0.28 : 0.46))
        for x: CGFloat in [18.8, 45.2] {
            art.fill(oval(x, 35.8, 6.4, 3.8), color(0xE86688, 0xFF8AA8).opacity(dark ? 0.44 : 0.36))
        }

        let beakRim = color(0xB55718, 0xB85C1C).opacity(0.55)
        let lip: (halfWidth: CGFloat, y: CGFloat, top: CGFloat, bottom: CGFloat) = switch mood {
        case .waiting: (3, 34.4, 32.6, 37.6)
        case .happy: (3.4, 34.2, 32, 37.8)
        case .joy: (3.3, 34.2, 31.4, 35)
        case .sleeping: (2.3, 34.8, 33.4, 37)
        }
        if mood == .joy {
            art.fill(lens(halfWidth: 3, y: 34.2, top: 31.8, bottom: 38.8), color(0xA83E32, 0x9C382C))
        }
        art.gradient(
            lens(halfWidth: lip.halfWidth, y: lip.y, top: lip.top, bottom: lip.bottom),
            color(0xFFB85C, 0xFFC470), color(0xEC8436, 0xF59546), stroke: beakRim, width: 1
        )
        if mood == .happy {
            art.stroke(arc((29.6, 34.5), (34.4, 34.5), (32, 35.8)), beakRim, 0.9)
        }
        if isPerched {
            for x: CGFloat in [19, 45] {
                art.fill(oval(x, 49.5, 12.4, 8), top, stroke: rim, width: 1.3)
            }
        }
    }

    private func sparrowEyes(_ art: Drawing) {
        for x: CGFloat in [23.8, 40.2] {
            switch mood {
            case .waiting, .happy:
                art.fill(oval(x, 31, 5.2, 5.2), ink)
                art.fill(oval(x + 0.9, 30, 1.8, 1.8), Sky.companionEyeHighlight)
            case .joy:
                art.stroke(arc((x - 3, 32), (x + 3, 32), (x, 28.4)), ink, 2.5)
            case .sleeping:
                art.stroke(arc((x - 3, 31), (x + 3, 31), (x, 34.2)), ink, 2.2)
            }
        }
    }

    private var catWhite: Color { color(0xFFFDF8, 0xFFFBF2) }

    private func cat(_ art: Drawing) {
        let top = color(0xFFD699, 0xF7C47E)
        let bottom = color(0xF08A3C, 0xD97A34)
        let rim = color(0x9E4710, 0xFFE2B8).opacity(dark ? 0.54 : 0.48)
        let stripe = color(0xC95D18, 0x9E4412).opacity(dark ? 0.68 : 0.72)
        let tailAngle: Double = switch mood {
        case .waiting: 2
        case .happy: -10
        case .joy: -20
        case .sleeping: 22
        }
        let tail = figure(from: (48, 46.2)) {
            $0.cubic((57.8, 38.2), (53.6, 46.8), (58.2, 43.2))
            $0.cubic((53.3, 36.3), (57.5, 34.9), (54.4, 34.1))
            $0.cubic((53.5, 41.3), (52.5, 38), (54.2, 39.4))
            $0.cubic((48, 42.4), (52.8, 43), (50.4, 43.2))
        }.rotated(tailAngle, around: (49, 44.5))
        art.gradient(tail, top, bottom, stroke: rim, width: 1.35)
        art.stroke(arc((54.1, 36.7), (57, 38.6), (56, 37.3)).rotated(tailAngle, around: (49, 44.5)), stripe, 1.65)

        let body = figure(from: (12, 37.5)) {
            $0.cubic((32, 19.2), (12, 26.2), (20.5, 19.2))
            $0.cubic((52, 37.5), (43.5, 19.2), (52, 26.2))
            $0.cubic((32, 52), (52, 47), (43.5, 52))
            $0.cubic((12, 37.5), (20.5, 52), (12, 47))
        }
        let ear = figure(from: (14, 29.2)) {
            $0.quad((16.2, 11.8), (13.4, 17))
            $0.quad((20.6, 11), (17.8, 9))
            $0.quad((27.6, 20.4), (25, 14.2))
        }
        let innerEar = figure(from: (16.5, 24.4)) {
            $0.quad((18.2, 14.2), (16.5, 17.2))
            $0.quad((20.6, 14.1), (19.1, 12.9))
            $0.quad((24.5, 19.8), (23.1, 16))
        }
        crown(art, scale: 0.8, bottom: 19.9)
        art.gradient(body.union(ear).union(ear.mirrored), top, bottom, stroke: rim, width: 1.5)
        for shape in [innerEar, innerEar.mirrored] {
            art.fill(shape, color(0xF4937A, 0xE8898A).opacity(dark ? 0.55 : 0.62))
        }
        let sideStripe = line((27.6, 20.9), (28.5, 23.6))
        art.stroke(line((32, 20.1), (32, 23.7)), stripe, 2)
        art.stroke(sideStripe, stripe, 1.75)
        art.stroke(sideStripe.mirrored, stripe, 1.75)
        art.fill(oval(32, 40, 20.8, 11.4), color(0xFFF6E6, 0xFFF0D6).opacity(dark ? 0.78 : 0.84))
        for x: CGFloat in [17.6, 46.4] {
            art.fill(oval(x, 37.4, 6.6, 3.8), color(0xE85A3C, 0xFF8C82).opacity(dark ? 0.42 : 0.32))
        }
        art.fill(lens(halfWidth: 1.4, y: 35.6, top: 35.2, bottom: 37.3), color(0x8A3B24, 0x702E1E))
        catMouth(art)
        if isPerched {
            for x: CGFloat in [19, 45] {
                art.fill(oval(x, 49.5, 12.4, 8), top, stroke: rim, width: 1.3)
            }
        }
    }

    private func catMouth(_ art: Drawing) {
        switch mood {
        case .waiting:
            art.stroke(arc((28.4, 39.8), (35.6, 38.8), (32.2, 40.2)), ink, 1.95)
        case .happy:
            art.fill(figure(from: (33.9, 38.9)) {
                $0.addLine(to: point((35.8, 38.6)))
                $0.addLine(to: point((35, 41.3)))
            }, catWhite, stroke: ink, width: 0.95)
            art.stroke(figure(from: (27, 38.5), closed: false) {
                $0.quad((32, 38.3), (29.5, 41))
                $0.quad((37, 38.5), (34.5, 41))
            }, ink, 1.95)
        case .joy:
            art.fill(figure(from: (33.8, 39.4)) {
                $0.addLine(to: point((35.7, 38.4)))
                $0.addLine(to: point((35.2, 41.3)))
            }, catWhite, stroke: ink, width: 0.95)
            art.stroke(arc((27.6, 40), (38.2, 36.8), (33, 40.6)), ink, 2.15)
            art.stroke(arc((37.6, 35.9), (38.1, 38.1), (38.7, 36.8)), ink, 1.5)
        case .sleeping:
            art.fill(figure(from: (30.6, 38.9)) {
                $0.cubic((34.2, 38.9), (30.5, 42.6), (34.3, 42.6))
            }, color(0xF07A86, 0xEB7E8E), stroke: ink, width: 1.15)
            art.stroke(figure(from: (29, 38.8), closed: false) {
                $0.quad((32, 38.5), (30.5, 40.1))
                $0.quad((35, 38.8), (33.5, 40.1))
            }, ink, 1.85)
        }
    }

    private func catEyes(_ art: Drawing) {
        switch mood {
        case .waiting:
            for x: CGFloat in [23.2, 40.8] {
                let clipped = art.clipped(to: Path(CGRect(x: x - 5, y: 29.8, width: 10, height: 8)))
                clipped.fill(oval(x, 32.2, 7.6, 5.8), catWhite, stroke: ink, width: 0.9)
                clipped.fill(oval(x + 1.8, 32.4, 3.9, 3.9), ink)
                clipped.fill(oval(x + 2.4, 31.6, 1.3, 1.3), Sky.companionEyeHighlight)
            }
            let lid = line((19, 29.8), (27.3, 30.1))
            art.stroke(lid, ink, 2)
            art.stroke(lid.mirrored, ink, 2)
        case .happy:
            for x: CGFloat in [23.4, 40.6] {
                art.fill(oval(x, 32.4, 5.5, 5.5), ink)
                art.fill(oval(x + 0.9, 31.4, 1.9, 1.9), Sky.companionEyeHighlight)
            }
            art.stroke(arc((20.6, 28.1), (26, 28.4), (23.4, 27.5)), ink, 1.45)
            art.stroke(arc((38, 28.3), (43.4, 27.5), (40.8, 27)), ink, 1.45)
        case .joy:
            let lid = arc((19.2, 31.3), (27.4, 32.1), (23.4, 30.1))
            let underLid = figure(from: (19.2, 31.3)) {
                $0.quad((27.4, 32.1), (23.4, 30.1))
                $0.addLine(to: point((27.4, 36)))
                $0.addLine(to: point((19.2, 36)))
            }
            for (x, mask) in [(CGFloat(23.4), underLid), (CGFloat(40.6), underLid.mirrored)] {
                let clipped = art.clipped(to: mask)
                clipped.fill(oval(x, 32.5, 6.8, 4.4), catWhite)
                clipped.fill(oval(x + 0.8, 32.8, 3.5, 3.5), ink)
                clipped.fill(oval(x + 1.4, 32.2, 1.1, 1.1), Sky.companionEyeHighlight)
            }
            art.stroke(lid, ink, 2.2)
            art.stroke(lid.mirrored, ink, 2.2)
            art.stroke(arc((19.8, 28.5), (26.6, 29.3), (23.2, 28.7)), ink, 1.6)
            art.stroke(arc((37.8, 28.4), (44.6, 27.2), (41.2, 26.4)), ink, 1.7)
        case .sleeping:
            for x: CGFloat in [23.5, 40.5] {
                art.stroke(arc((x - 3.3, 32.2), (x + 3.3, 32.2), (x, 35.4)), ink, 2.2)
            }
        }
    }

    private var pandaWhite: Color { Sky.rgb(0xFFFDF7) }

    private func panda(_ art: Drawing) {
        let sleeping = mood == .sleeping
        let top = color(0xFFF9EE, 0xF5EEE2)
        let bottom = color(0xE5DAC6, 0xD4CBBE)
        let patchTop = color(0x524B5A, 0x64607C)
        let patchBottom = color(0x3B3544, 0x4B4763)
        let rim = color(0x4A4250, 0xF4EEFF).opacity(dark ? 0.56 : 0.48)
        let limbRim = color(0x3B3544, 0xF4EEFF).opacity(dark ? 0.46 : 0.40)

        func limb(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, angle: Double) {
            let shape = oval(x, y, width, height).rotated(angle, around: (x, y))
            art.gradient(shape, patchTop, patchBottom, stroke: limbRim, width: 1.25)
        }

        switch mood {
        case .waiting: break
        case .happy:
            limb(52.6, 37, 11.2, 6.8, angle: -32)
        case .joy:
            limb(9.4, 33.8, 11.6, 6.8, angle: 40)
            limb(54.6, 33.8, 11.6, 6.8, angle: -40)
        case .sleeping:
            limb(12.2, 49.2, 9.2, 6.4, angle: -14)
            limb(51.8, 49.2, 9.2, 6.4, angle: 14)
        }

        let body = sleeping ? figure(from: (8.5, 39.5)) {
            $0.cubic((32, 23), (8.5, 28.5), (17.5, 23))
            $0.cubic((55.5, 39.5), (46.5, 23), (55.5, 28.5))
            $0.cubic((32, 52.5), (55.5, 48.2), (46.5, 52.5))
            $0.cubic((8.5, 39.5), (17.5, 52.5), (8.5, 48.2))
        } : figure(from: (11.5, 37)) {
            $0.cubic((32, 17.6), (11.5, 24.8), (20.2, 17.6))
            $0.cubic((52.5, 37), (43.8, 17.6), (52.5, 24.8))
            $0.cubic((32, 52), (52.5, 47), (44.2, 52))
            $0.cubic((11.5, 37), (19.8, 52), (11.5, 47))
        }
        let ear = sleeping ? oval(16.4, 24.8, 11.4, 11.4) : oval(17.2, 18.8, 12.2, 12.2)
        crown(art, scale: 0.82, bottom: 18.3)
        art.gradient(ear, patchTop, patchBottom)
        art.gradient(ear.mirrored, patchTop, patchBottom)
        art.gradient(body, top, bottom)
        art.stroke(body.union(ear).union(ear.mirrored), rim, dark ? 1.55 : 1.5)

        art.fill(oval(32, sleeping ? 46.2 : 44.8, sleeping ? 26.4 : 22.4, 11.2),
                 color(0xFFFDF8, 0xFFFBF2).opacity(dark ? 0.28 : 0.50))
        let blushX: CGFloat = sleeping ? 16.4 : 16.8
        for x in [blushX, 64 - blushX] {
            art.fill(oval(x, sleeping ? 39.6 : 37.4, sleeping ? 6 : 5.8, 3.4),
                     color(0xF07E84, 0xFF98AF).opacity(dark ? 0.46 : 0.38))
        }
        let patch: Path
        if sleeping {
            patch = oval(23.4, 34.8, 8.4, 6.4).rotated(-14, around: (23.4, 34.8))
        } else {
            patch = oval(23.2, 31.6, 8.8, 7.1).rotated(-15, around: (23.2, 31.6))
        }
        art.gradient(patch, patchTop, patchBottom)
        art.gradient(patch.mirrored, patchTop, patchBottom)

        art.fill(oval(32, sleeping ? 37.6 : 35.3, sleeping ? 4.6 : 4.8, sleeping ? 2.9 : 3), ink)
        switch mood {
        case .waiting:
            art.stroke(arc((29.6, 39.4), (34.4, 39.4), (32, 38.6)), ink, 1.9)
        case .happy:
            art.stroke(arc((28.6, 38.4), (35.4, 38.4), (32, 42)), ink, 2)
        case .joy:
            art.fill(figure(from: (28.4, 38.4)) {
                $0.quad((35.6, 38.4), (32, 44))
            }, color(0xE87A82, 0xEB848E), stroke: ink, width: 1.6)
            limb(21.2, 50.8, 9.6, 6.6, angle: -18)
            limb(42.8, 50.8, 9.6, 6.6, angle: 18)
            for x: CGFloat in [21.2, 42.8] {
                art.fill(oval(x, 51.2, 3.8, 2.6), top.opacity(dark ? 0.72 : 0.75))
            }
        case .sleeping:
            art.fill(oval(32, 40.6, 3.2, 2.5), ink.opacity(0.78))
            art.stroke(arc((26.2, 48.2), (37.8, 48.2), (32, 50.4)), color(0x4A4250, 0x4A425C).opacity(0.3), 1.15)
            limb(22, 45.8, 13.6, 6.4, angle: 14)
            limb(42, 45.8, 13.6, 6.4, angle: -14)
            art.fill(oval(36.8, 40.3, 5.5, 5.5), color(0xC4E4FF, 0xD8EEFF).opacity(dark ? 0.68 : 0.72),
                     stroke: color(0x6EA5D7, 0xFFFFFF).opacity(dark ? 0.85 : 0.65), width: 0.9)
            art.fill(oval(37.7, 39.3, 1.6, 1.6), .white.opacity(0.95))
        }

        if isPerched {
            limb(19, 49.5, 12.4, 8, angle: 0)
            limb(45, 49.5, 12.4, 8, angle: 0)
        } else if mood == .waiting || mood == .happy {
            limb(17, 45.6, 10.4, 6.2, angle: 24)
            if mood == .waiting {
                limb(47, 45.6, 10.4, 6.2, angle: -24)
            }
        }
    }

    private func pandaEyes(_ art: Drawing) {
        for x: CGFloat in [23.4, 40.6] {
            switch mood {
            case .waiting:
                let clipped = art.clipped(to: Path(CGRect(x: x - 4, y: 31, width: 8, height: 5)))
                clipped.fill(oval(x, 31.5, 4.7, 4.7), pandaWhite)
                clipped.fill(oval(x - 0.2, 32.2, 2.5, 2.5), ink)
                art.stroke(line((x - 2.8, 31), (x + 2.8, 31)), ink, 1.3)
            case .happy:
                art.fill(oval(x, 31.5, 4.3, 4.3), pandaWhite)
                art.fill(oval(x + 0.2, 31.6, 3.24, 3.24), ink)
                art.fill(oval(x + 0.9, 30.8, 1.44, 1.44), Sky.companionEyeHighlight)
            case .joy:
                art.stroke(arc((x - 2.8, 32.5), (x + 2.8, 32.5), (x, 29.4)), pandaWhite, 2.3)
            case .sleeping:
                art.stroke(arc((x - 2.6, 34.4), (x + 2.6, 34.4), (x, 36.9)), pandaWhite, 2.1)
            }
        }
    }
}

private typealias Coordinates = (x: CGFloat, y: CGFloat)

private func point(_ xy: Coordinates) -> CGPoint { CGPoint(x: xy.x, y: xy.y) }

private func figure(from start: Coordinates, closed: Bool = true, _ draw: (inout Path) -> Void) -> Path {
    var path = Path()
    path.move(to: point(start))
    draw(&path)
    if closed { path.closeSubpath() }
    return path
}

private func line(_ from: Coordinates, _ to: Coordinates) -> Path {
    figure(from: from, closed: false) { $0.addLine(to: point(to)) }
}

private func arc(_ from: Coordinates, _ to: Coordinates, _ control: Coordinates) -> Path {
    figure(from: from, closed: false) { $0.quad(to, control) }
}

private func lens(halfWidth: CGFloat, y: CGFloat, top: CGFloat, bottom: CGFloat) -> Path {
    let left = (32 - halfWidth, y)
    let right = (32 + halfWidth, y)
    return figure(from: left) {
        $0.quad(right, (32, top))
        $0.quad(left, (32, bottom))
    }
}

private func oval(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> Path {
    Path(ellipseIn: CGRect(x: x - width / 2, y: y - height / 2, width: width, height: height))
}

private extension Path {
    var mirrored: Path {
        applying(CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: 64, ty: 0))
    }

    func rotated(_ degrees: Double, around pivot: Coordinates) -> Path {
        applying(CGAffineTransform(translationX: pivot.x, y: pivot.y)
            .rotated(by: CGFloat(degrees * .pi / 180))
            .translatedBy(x: -pivot.x, y: -pivot.y))
    }

    mutating func quad(_ to: Coordinates, _ control: Coordinates) {
        addQuadCurve(to: point(to), control: point(control))
    }

    mutating func cubic(_ to: Coordinates, _ control1: Coordinates, _ control2: Coordinates) {
        addCurve(to: point(to), control1: point(control1), control2: point(control2))
    }
}

private struct Drawing {
    var context: GraphicsContext

    init(_ context: GraphicsContext, size: CGSize) {
        self.context = context
        self.context.scaleBy(x: size.width / 64, y: size.height / 60)
    }

    func clipped(to path: Path) -> Drawing {
        var clipped = self
        clipped.context.clip(to: path)
        return clipped
    }

    func fill(_ path: Path, _ color: Color, stroke rim: Color = .clear, width: CGFloat = 0) {
        context.fill(path, with: .color(color))
        if width > 0 { stroke(path, rim, width) }
    }

    func gradient(_ path: Path, _ top: Color, _ bottom: Color, stroke rim: Color = .clear, width: CGFloat = 0) {
        let bounds = path.boundingRect
        context.fill(path, with: .linearGradient(
            Gradient(colors: [top, bottom]),
            startPoint: CGPoint(x: bounds.midX, y: bounds.minY),
            endPoint: CGPoint(x: bounds.midX, y: bounds.maxY)
        ))
        if width > 0 { stroke(path, rim, width) }
    }

    func stroke(_ path: Path, _ color: Color, _ width: CGFloat) {
        context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }
}
