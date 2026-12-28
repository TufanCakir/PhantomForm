//
//  GhostStage.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import SwiftUI

struct GhostStage: View {

    static let transformationDuration = 1.15

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion: Bool

    let isGhost: Bool
    let portalOpen: Bool
    let transformationStarted: Date?

    var style: FighterStyle = .classic
    var hair: HairAppearance = .standard

    private var formColor: Color {
        isGhost ? .phantomForm : .humanForm
    }

    private var stageAccent: Color {
        portalOpen ? .ghostViolet : formColor
    }

    private var environmentColor: Color {
        if portalOpen {
            return .crystalColor
        }

        return isGhost
            ? .ghostWorldColor
            : .laboratoryColor
    }

    var body: some View {
        TimelineView(
            .animation(
                paused: reduceMotion
                    || (!portalOpen && transformationStarted == nil && !isGhost)
            )
        ) { timeline in
            Canvas { rawContext, size in
                var context = rawContext
                let scale = min(size.width / 400, size.height / 500)
                let offsetX = (size.width - 400 * scale) / 2
                let offsetY = (size.height - 500 * scale) / 2
                context.translateBy(x: offsetX, y: offsetY)
                context.scaleBy(x: scale, y: scale)
                let time =
                    reduceMotion
                    ? 0 : timeline.date.timeIntervalSinceReferenceDate
                let elapsed = transformationStarted.map {
                    timeline.date.timeIntervalSince($0)
                }
                let progress =
                    elapsed.map {
                        min(1, max(0, $0 / Self.transformationDuration))
                    } ?? 1
                drawSetting(in: context, time: time)
                if progress < 1 {
                    drawTransformation(
                        in: context,
                        progress: progress,
                        time: time
                    )
                } else {
                    let artwork = MikaArtwork(
                        isGhost: isGhost,
                        time: time,
                        style: style,
                        hair: hair
                    )
                    if isGhost {
                        var glow = context
                        glow.addFilter(
                            .shadow(
                                color: .ghostCyan.opacity(0.55),
                                radius: 5,
                                options: .shadowOnly
                            )
                        )
                        glow.drawLayer { layer in
                            artwork.draw(in: layer)
                        }
                    }
                    artwork.draw(in: context)
                }
            }
        }
        .background(Color.backgroundColor)
        .clipShape(.rect(cornerRadius: 24))
        .overlay {
            RoundedRectangle(cornerRadius: 24)
                .strokeBorder(stageAccent.opacity(0.28), lineWidth: 1.5)
        }
        .accessibilityElement(children: .ignore)
    }
    private func drawSetting(in context: GraphicsContext, time: Double) {
        let bounds = CGRect(x: 0, y: 0, width: 400, height: 500)
        let center = CGPoint(x: 200, y: 214)
        let edge = stageAccent
        context.fill(
            Path(bounds),
            with: .radialGradient(
                Gradient(colors: [
                    environmentColor.opacity(portalOpen ? 0.65 : 0.85),
                    Color.backgroundColor,
                ]),
                center: center,
                startRadius: 20,
                endRadius: 340
            )
        )
        let opening = CGRect(x: 73, y: 52, width: 254, height: 330)
        let rim = Path(roundedRect: opening, cornerRadius: 117)
        let outerRim = Path(
            roundedRect: opening.insetBy(dx: -11, dy: -11),
            cornerRadius: 128
        )
        context.stroke(
            outerRim,
            with: .color(edge.opacity(0.22)),
            style: StrokeStyle(lineWidth: 2, dash: [8, 6])
        )
        context.stroke(
            rim,
            with: .color(edge.opacity(portalOpen ? 0.9 : 0.25)),
            lineWidth: 5
        )
        if portalOpen {
            var interior = context
            interior.clip(to: rim)
            interior.fill(
                rim,
                with: .radialGradient(
                    Gradient(colors: [
                        Color.ghostViolet,
                        Color.crystalColor, .backgroundColor,
                    ]),
                    center: center,
                    startRadius: 10,
                    endRadius: 195
                )
            )
            for index in 0..<22 {
                let angle = Double(index) * .pi / 11 + time * 0.45
                let radius = 20.0 + Double(index) * 5.5
                let point = CGPoint(
                    x: center.x + cos(angle) * radius,
                    y: center.y + sin(angle) * radius * 1.32
                )
                interior.fill(
                    Path(
                        ellipseIn: CGRect(
                            x: point.x,
                            y: point.y,
                            width: 3.5,
                            height: 3.5
                        )
                    ),
                    with: .color(
                        index.isMultiple(of: 3) ? .ghostWhite : .ghostCyan
                    )
                )
            }
        }
        // Perspektivisches Cyber-Bodenraster
        var grid = Path()
        for index in -4...4 {
            grid.move(to: CGPoint(x: 200 + index * 22, y: 367))
            grid.addLine(to: CGPoint(x: 200 + index * 78, y: 500))
        }
        for y in [374, 389, 413, 449, 498] {
            grid.move(to: CGPoint(x: 0, y: y))
            grid.addLine(to: CGPoint(x: 400, y: y))
        }
        context.stroke(grid, with: .color(edge.opacity(0.18)), lineWidth: 1)
        // Bodenschatten (skaliert leicht beim Schweben)
        let shadowScale: CGFloat = isGhost ? 0.82 : 1.0
        let shadowW = 176 * shadowScale
        let shadow = Path(
            ellipseIn: CGRect(
                x: 200 - shadowW / 2,
                y: 434,
                width: shadowW,
                height: 20 * shadowScale
            )
        )
        context.fill(
            shadow,
            with: .color(.backgroundColor.opacity(isGhost ? 0.35 : 0.6))
        )
    }
    private func drawTransformation(
        in context: GraphicsContext,
        progress: Double,
        time: Double
    ) {
        let travel = min(1, max(0, (progress - 0.06) / 0.84))
        let smoothstep = travel * travel * (3 - 2 * travel)
        let eased = smoothstep * smoothstep * (3 - 2 * smoothstep)
        let upper = 279 - 195 * eased
        let lower = 279 + 185 * eased
        let positions = upper == lower ? [upper] : [upper, lower]
        let fadeIn = min(1, max(0, progress / 0.14))
        let fadeOut = min(1, max(0, (1 - progress) / 0.22))
        let strength = fadeIn * fadeIn * (3 - 2 * fadeIn) * fadeOut
        var glow = context
        glow.addFilter(.blur(radius: 10))
        for y in positions {
            let halo = Path(
                ellipseIn: CGRect(x: 74, y: y - 16, width: 252, height: 32)
            )
            glow.stroke(
                halo,
                with: .color(.phantomForm.opacity(strength * 0.75)),
                lineWidth: 14
            )
            drawRingHalf(in: context, y: y, front: false, strength: strength)
        }
        let revealed = Path(
            CGRect(x: 0, y: upper, width: 400, height: lower - upper)
        )
        var previousForm = context
        previousForm.clip(to: revealed, options: .inverse)
        MikaArtwork(
            isGhost: !isGhost,
            time: time,
            style: style,
            hair: hair
        )
        .draw(in: previousForm)
        var nextForm = context
        nextForm.clip(to: revealed)
        MikaArtwork(
            isGhost: isGhost,
            time: time,
            style: style,
            hair: hair
        )
        .draw(in: nextForm)
        for y in positions {
            drawRingHalf(in: context, y: y, front: true, strength: strength)
        }
    }
    private func drawRingHalf(
        in context: GraphicsContext,
        y: Double,
        front: Bool,
        strength: Double
    ) {
        // Draw the arc directly so the light has no rectangular clipping edge.
        var ring = Path()
        ring.addRelativeArc(
            center: .zero,
            radius: 1,
            startAngle: front ? .zero : .degrees(180),
            delta: .degrees(180),
            transform: CGAffineTransform(
                a: 126,
                b: 0,
                c: 0,
                d: 16,
                tx: 200,
                ty: y
            )
        )
        context.stroke(
            ring,
            with: .color(.phantomForm.opacity(strength * 0.92)),
            lineWidth: 5.5
        )
        context.stroke(
            ring,
            with: .color(.transformation.opacity(strength)),
            lineWidth: 2.2
        )
    }
}

// MARK: - Stilisierter Anime Character (Mika)

struct MikaArtwork {
    let isGhost: Bool
    let time: Double
    var walkFrame: Int? = nil
    var heading: MikaHeading = .front
    var strike: Int? = nil
    // Lineart & Cel-Shading Palette
    private let ink = Color(red: 0.04, green: 0.045, blue: 0.07)
    // Hauttöne (Base + Cel-Shadow + Blush)
    private let skinBase = Color(red: 0.98, green: 0.78, blue: 0.65)
    private let skinShade = Color(red: 0.86, green: 0.60, blue: 0.49)
    private let ghostSkinBase = Color(red: 0.90, green: 0.73, blue: 0.64)
    private let ghostSkinShade = Color(red: 0.74, green: 0.54, blue: 0.48)
    private let blushColor = Color(red: 0.95, green: 0.42, blue: 0.48)

    var style: FighterStyle = .classic
    var hair: HairAppearance = .standard

    private var hairColor: Color {
        Color(hex: isGhost ? hair.ghostColor : hair.humanColor)
    }

    private var outfit:
        (
            top: Color,
            accent: Color,
            pants: Color,
            ghost: Color
        )
    {
        if let colors = style.colors {
            return palette(
                colors.top,
                colors.accent,
                colors.pants,
                colors.ghost
            )
        }
        return switch style.preset {

        // MARK: - Original

        case .classic:
            palette("171A24", "E02945", "3D73BD", "12141F")

        // MARK: - Fighters

        case .nova:
            palette("A13057", "FFD166", "4D2945", "521742")

        case .atlas:
            palette("3D5242", "87FFC4", "546647", "1A4542")

        case .nyx:
            palette("211C38", "A78BFA", "302A48", "171326")

        case .vex:
            palette("16313D", "00E5FF", "22315C", "102E35")

        case .echo:
            palette("285C48", "87FFC4", "19372F", "102C26")

        case .kairo:
            palette("522032", "FF416C", "38202C", "291019")

        case .zero:
            palette("465666", "F2F5FA", "263B50", "111925")

        // MARK: - Skins

        case .aurora:
            palette("266394", "00E5FF", "6546A8", "243B7A")

        case .street:
            palette("523D6B", "FF9F43", "333333", "331F47")

        case .ectoplasm:
            palette("102C26", "00FF88", "285C48", "081C15")

        case .crimson:
            palette("38202C", "FF5470", "521C2D", "240C16")

        case .void:
            palette("211C38", "A78BFA", "302A48", "10101C")

        case .glacier:
            palette("22315C", "D5FFF5", "4D8DFF", "16313D")

        case .solar:
            palette("614629", "FFD166", "382C20", "302416")

        case .spectral:
            palette("22315C", "00E5FF", "192538", "102E35")

        case .monochrome:
            palette("263B50", "F2F5FA", "475569", "080B12")

        case .royal:
            palette("493B68", "DEB4FF", "282344", "211C38")

        case .sovereign:
            palette("080B12", "00E5FF", "111925", "080B12")
        }
    }

    private func palette(
        _ top: String,
        _ accent: String,
        _ pants: String,
        _ ghost: String
    ) -> (
        top: Color,
        accent: Color,
        pants: Color,
        ghost: Color
    ) {
        (
            Color(hex: top),
            Color(hex: accent),
            Color(hex: pants),
            Color(hex: ghost)
        )
    }
    private var shirtBase: Color { outfit.top }
    private var shirtShade: Color {
        style == .classic
            ? Color(red: 0.04, green: 0.045, blue: 0.07) : .black.opacity(0.35)
    }
    private var crimson: Color { outfit.accent }
    private var denimBase: Color { outfit.pants }
    private var denimShade: Color {
        style == .classic
            ? Color(red: 0.14, green: 0.28, blue: 0.50) : .black.opacity(0.30)
    }
    private var ghostSuitBase: Color { outfit.ghost }
    private var ghostSuitHighlight: Color {
        style == .classic
            ? Color(red: 0.18, green: 0.22, blue: 0.30)
            : outfit.accent.opacity(0.40)
    }
    private let ghostWhite = Color.ghostWhite
    private let ghostWhiteShade = Color(red: 0.72, green: 0.80, blue: 0.90)
    private var ectoGreen: Color {
        style == .classic
            ? Color.ghostGreen : outfit.accent
    }
    // Augen
    private let eyeNormalTop = Color(red: 0.06, green: 0.25, blue: 0.58)
    private let eyeNormalBottom = Color(red: 0.25, green: 0.78, blue: 1.0)
    private let eyeGhostTop = Color(red: 0.0, green: 0.45, blue: 0.20)
    private let eyeGhostBottom = Color(red: 0.35, green: 1.0, blue: 0.55)
    func draw(in context: GraphicsContext) {
        var context = context
        if heading == .side {
            context.translateBy(x: 200, y: 0)
            context.scaleBy(x: 0.80, y: 1)
            context.translateBy(x: -200, y: 0)
        }
        let skin =
            style.preset == .atlas
            ? Color(red: 0.64, green: 0.40, blue: 0.29)
            : (isGhost ? ghostSkinBase : skinBase)
        let shade =
            style.preset == .atlas
            ? Color(red: 0.48, green: 0.28, blue: 0.22)
            : (isGhost ? ghostSkinShade : skinShade)
        let sway = isGhost ? CGFloat(sin(time * 3.4) * 3.5) : 0
        if hair.style == .braided {
            let braid = Path { path in
                path.move(to: CGPoint(x: 163, y: 145))
                path.addQuadCurve(
                    to: CGPoint(x: 137, y: 253),
                    control: CGPoint(x: 106, y: 169)
                )
                path.addQuadCurve(
                    to: CGPoint(x: 159, y: 215),
                    control: CGPoint(x: 153, y: 239)
                )
                path.addLine(to: CGPoint(x: 182, y: 154))
                path.closeSubpath()
            }
            context.fill(braid, with: .color(hairColor))
            strokeInk(braid, width: 3, in: context)
        }
        backHair(sway: sway, in: context)
        if let walkFrame {
            let frame = Self.walkCycle[walkFrame]
            drawLeg(right: false, scale: frame.leftLeg, in: context)
            drawLeg(right: true, scale: frame.rightLeg, in: context)
            armsAndHands(
                skin: skin,
                shade: shade,
                swing: frame.swing,
                in: context
            )
        } else {
            legsAndSuit(in: context)
            shoesOrBoots(in: context)
            let reach: Double
            if let strike {
                reach = strike == 0 ? (isGhost ? -34 : -60) : -16
            } else {
                reach = 0
            }
            armsAndHands(
                skin: skin,
                shade: shade,
                strikeReach: reach,
                in: context
            )
        }
        torso(skin: skin, shade: shade, sway: sway, in: context)
        drawOutfitDetails(in: context)
        if heading == .front {
            head(skin: skin, shade: shade, sway: sway, in: context)
        } else {
            turnedHead(skin: skin, in: context)
        }
        if style.preset == .atlas && heading != .back {
            let visor = Path(
                roundedRect: CGRect(
                    x: heading == .side ? 216 : 164,
                    y: 175,
                    width: heading == .side ? 30 : 72,
                    height: 15
                ),
                cornerRadius: 6
            )
            context.fill(
                visor,
                with: .color(Color(red: 0.12, green: 0.30, blue: 0.30))
            )
            strokeInk(visor, width: 3, in: context)
            drawStroke(
                [
                    (heading == .side ? 220 : 170, 179),
                    (heading == .side ? 239 : 230, 179),
                ],
                color: .mint,
                width: 2,
                in: context
            )
        }
    }

    private func drawOutfitDetails(in context: GraphicsContext) {
        guard style != .classic else { return }

        let accent = outfit.accent
        let trim = style.preset == .aurora ? Color.white : accent

        let lines: [[(CGFloat, CGFloat)]]

        switch style.preset {
        case .classic:
            return

        case .aurora:
            lines = [
                [(173, 235), (182, 253), (175, 279)],
                [(227, 235), (218, 253), (225, 279)],
            ]

        case .street:
            lines = [
                [(172, 237), (194, 257), (194, 286)],
                [(227, 237), (206, 257), (206, 286)],
            ]

        case .nova:
            lines = [
                [(174, 237), (190, 240), (225, 277), (228, 283)]
            ]

        case .atlas:
            lines = [
                [(173, 243), (183, 237), (217, 237), (227, 243)],
                [(178, 272), (222, 272)],
            ]

        case .nyx:
            lines = [
                [(175, 237), (200, 262), (225, 237)],
                [(185, 272), (200, 284), (215, 272)],
            ]

        case .vex:
            lines = [
                [(178, 238), (178, 280)],
                [(222, 238), (222, 280)],
                [(178, 258), (222, 258)],
            ]

        case .echo:
            lines = [
                [(175, 240), (200, 250), (225, 240)],
                [(175, 265), (200, 275), (225, 265)],
            ]

        case .kairo:
            lines = [
                [(175, 237), (213, 258), (188, 282)],
                [(225, 237), (215, 246)],
            ]

        case .zero:
            lines = [
                [(174, 240), (226, 240)],
                [(174, 252), (226, 252)],
                [(185, 272), (215, 272)],
            ]

        case .ectoplasm:
            lines = [
                [(175, 238), (185, 255), (175, 280)],
                [(225, 238), (215, 255), (225, 280)],
            ]

        case .crimson:
            lines = [
                [(175, 238), (225, 280)],
                [(225, 238), (175, 280)],
            ]

        case .void:
            lines = [
                [
                    (200, 235), (225, 260), (200, 285),
                    (175, 260), (200, 235),
                ]
            ]

        case .glacier:
            lines = [
                [(200, 235), (200, 285)],
                [(175, 247), (225, 273)],
                [(225, 247), (175, 273)],
            ]

        case .solar:
            lines = [
                [
                    (180, 242), (220, 242), (220, 278),
                    (180, 278), (180, 242),
                ]
            ]

        case .spectral:
            lines = [
                [
                    (175, 240), (190, 250), (175, 260),
                    (190, 270), (175, 280),
                ],
                [
                    (225, 240), (210, 250), (225, 260),
                    (210, 270), (225, 280),
                ],
            ]

        case .monochrome:
            lines = [
                [(175, 245), (225, 245)],
                [(175, 275), (225, 275)],
            ]

        case .royal:
            lines = [
                [
                    (175, 245), (185, 270), (200, 250),
                    (215, 270), (225, 245),
                ]
            ]

        case .sovereign:
            lines = [
                [(175, 235), (200, 250), (225, 235)],
                [(200, 250), (200, 285)],
                [(180, 275), (200, 285), (220, 275)],
            ]
        }

        for line in lines {
            drawStroke(
                line,
                color: ink,
                width: 7,
                in: context
            )

            drawStroke(
                line,
                color: trim,
                width: 3.5,
                in: context
            )
        }

        if style.preset == .street || style.preset == .atlas
            || style.preset == .zero
        {

            let panel = Path(
                roundedRect: CGRect(
                    x: 184,
                    y: 270,
                    width: 32,
                    height: 13
                ),
                cornerRadius: 4
            )

            context.fill(panel, with: .color(outfit.top))
            strokeInk(panel, width: 2, in: context)
        }
    }
    static var walkFrameCount: Int { walkCycle.count }
    private static let walkCycle:
        [(leftLeg: CGFloat, rightLeg: CGFloat, swing: Double)] = [
            (1, 0.79, 10),
            (0.91, 0.95, 4),
            (0.79, 1, -10),
            (0.95, 0.91, -4),
        ]
    private func drawLeg(
        right: Bool,
        scale: CGFloat,
        in context: GraphicsContext
    ) {
        var limb = context
        limb.clip(
            to: Path(CGRect(x: right ? 200 : 0, y: 0, width: 200, height: 500))
        )
        limb.translateBy(x: 0, y: 293)
        limb.scaleBy(x: 1, y: scale)
        limb.translateBy(x: 0, y: -293)
        legsAndSuit(in: limb)
        shoesOrBoots(in: limb)
    }
    // MARK: - Individual fighter hair
    private var customHair: [CGPoint]? {
        let points: [(CGFloat, CGFloat)]
        switch hair.style {
        case .braided:
            points = [
                (148, 178), (137, 139), (148, 111), (174, 96), (207, 94),
                (240, 108), (258, 139), (248, 180), (230, 145), (199, 160),
                (175, 139),
            ]
        case .short:
            points = [
                (151, 170), (146, 128), (161, 111), (235, 111), (251, 128),
                (246, 170), (233, 139), (166, 139),
            ]
        case .asymmetric:
            points = [
                (146, 190), (137, 132), (155, 102), (196, 87), (235, 102),
                (259, 133), (250, 183), (221, 141), (177, 184), (184, 133),
            ]
        case .swept:
            points = [
                (149, 176), (139, 135), (158, 111), (199, 94), (259, 108),
                (245, 130), (220, 137), (183, 157), (165, 143),
            ]
        case .wild:
            points = [
                (148, 180), (132, 132), (151, 139), (143, 93), (177, 111),
                (190, 76), (211, 111), (239, 85), (243, 123), (267, 116),
                (249, 178), (225, 145), (202, 166), (176, 144),
            ]
        case .fierce:
            points = [
                (148, 178), (130, 100), (158, 118), (156, 76), (190, 105),
                (211, 68), (224, 107), (263, 84), (250, 177), (228, 143),
                (200, 163), (175, 143),
            ]
        case .geometric:
            points = [
                (150, 176), (143, 119), (167, 98), (232, 98), (257, 119),
                (248, 176), (230, 145), (213, 160), (190, 140), (168, 160),
            ]
        case .spiky:
            return nil
        }
        return points.map { CGPoint(x: $0.0, y: $0.1) }
    }

    private func drawCustomHair(sway: CGFloat, in context: GraphicsContext) {
        guard let design = customHair else { return }
        let points = design.map { point in
            CGPoint(
                x: point.x + sway * max(0, (170 - point.y) / 100),
                y: point.y
            )
        }
        guard let first = points.first else { return }
        var path = Path()
        path.move(to: first)
        path.addLines(Array(points.dropFirst()))
        path.closeSubpath()
        context.fill(path, with: .color(hairColor))
        var clipped = context
        clipped.clip(to: path)
        drawStroke(
            [(153, 125), (180, 118), (204, 124), (235, 116)],
            color: .white.opacity(isGhost ? 0.65 : 0.25),
            width: 4,
            in: clipped
        )
        strokeInk(path, width: 3, in: context)
    }

    // MARK: - Hintere Anime-Haarspitzen
    private func backHair(sway: CGFloat, in context: GraphicsContext) {
        if hair.style != .spiky {
            if hair.style == .short || hair.style == .geometric { return }
            var hair = Path()
            hair.move(to: CGPoint(x: 151, y: 145))
            hair.addQuadCurve(
                to: CGPoint(
                    x: 146 + sway,
                    y: self.hair.style == .asymmetric ? 223 : 199
                ),
                control: CGPoint(x: 133, y: 177)
            )
            hair.addLine(to: CGPoint(x: 200, y: 193))
            hair.addLine(
                to: CGPoint(
                    x: 252 + sway,
                    y: self.hair.style == .asymmetric ? 223 : 199
                )
            )
            hair.addQuadCurve(
                to: CGPoint(x: 249, y: 145),
                control: CGPoint(x: 265, y: 177)
            )
            hair.closeSubpath()
            context.fill(hair, with: .color(hairColor))
            context.fill(hair, with: .color(.black.opacity(0.18)))
            strokeInk(hair, width: 2.8, in: context)
            return
        }
        var spikes = Path()
        // Linke untere Nackenspitzen
        spikes.move(to: CGPoint(x: 158, y: 155))
        spikes.addQuadCurve(
            to: CGPoint(x: 134 + sway * 0.8, y: 194),
            control: CGPoint(x: 142, y: 175)
        )
        spikes.addQuadCurve(
            to: CGPoint(x: 154, y: 186),
            control: CGPoint(x: 146, y: 190)
        )
        spikes.addQuadCurve(
            to: CGPoint(x: 145 + sway, y: 212),
            control: CGPoint(x: 146, y: 200)
        )
        spikes.addQuadCurve(
            to: CGPoint(x: 168, y: 195),
            control: CGPoint(x: 158, y: 204)
        )
        // Rechte untere Nackenspitzen
        spikes.addLine(to: CGPoint(x: 232, y: 195))
        spikes.addQuadCurve(
            to: CGPoint(x: 254 + sway, y: 210),
            control: CGPoint(x: 242, y: 204)
        )
        spikes.addQuadCurve(
            to: CGPoint(x: 244, y: 186),
            control: CGPoint(x: 252, y: 198)
        )
        spikes.addQuadCurve(
            to: CGPoint(x: 264 + sway * 0.8, y: 192),
            control: CGPoint(x: 256, y: 190)
        )
        spikes.addQuadCurve(
            to: CGPoint(x: 242, y: 155),
            control: CGPoint(x: 256, y: 174)
        )
        spikes.closeSubpath()
        context.fill(spikes, with: .color(hairColor))
        context.fill(spikes, with: .color(.black.opacity(0.20)))
        strokeInk(spikes, width: 2.8, in: context)
    }
    // MARK: - Beine & Hose / Anzug
    private func legsAndSuit(in context: GraphicsContext) {
        if isGhost {
            var suit = Path()
            suit.move(to: CGPoint(x: 168, y: 288))
            suit.addQuadCurve(
                to: CGPoint(x: 232, y: 288),
                control: CGPoint(x: 200, y: 294)
            )
            suit.addCurve(
                to: CGPoint(x: 226, y: 392),
                control1: CGPoint(x: 236, y: 325),
                control2: CGPoint(x: 232, y: 360)
            )
            suit.addLine(to: CGPoint(x: 204, y: 392))
            suit.addCurve(
                to: CGPoint(x: 200, y: 334),
                control1: CGPoint(x: 203, y: 370),
                control2: CGPoint(x: 202, y: 350)
            )
            suit.addCurve(
                to: CGPoint(x: 195, y: 392),
                control1: CGPoint(x: 198, y: 350),
                control2: CGPoint(x: 197, y: 370)
            )
            suit.addLine(to: CGPoint(x: 173, y: 392))
            suit.addCurve(
                to: CGPoint(x: 168, y: 288),
                control1: CGPoint(x: 168, y: 360),
                control2: CGPoint(x: 165, y: 325)
            )
            suit.closeSubpath()
            context.fill(suit, with: .color(ghostSuitBase))
            strokeInk(suit, width: 3.0, in: context)
            // Leuchtender Ektoplasma-Gürtel
            var belt = Path()
            belt.move(to: CGPoint(x: 168, y: 287))
            belt.addQuadCurve(
                to: CGPoint(x: 232, y: 287),
                control: CGPoint(x: 200, y: 293)
            )
            belt.addLine(to: CGPoint(x: 231, y: 298))
            belt.addQuadCurve(
                to: CGPoint(x: 169, y: 298),
                control: CGPoint(x: 200, y: 304)
            )
            belt.closeSubpath()
            context.fill(belt, with: .color(ghostWhite))
            strokeInk(belt, width: 2.5, in: context)
            // Gürtelschnalle mit Grün-Kern
            let buckle = Path(
                roundedRect: CGRect(x: 191, y: 288, width: 18, height: 12),
                cornerRadius: 3
            )
            context.fill(buckle, with: .color(ectoGreen))
            strokeInk(buckle, width: 2.0, in: context)
        } else {
            var pants = Path()
            pants.move(to: CGPoint(x: 163, y: 288))
            pants.addQuadCurve(
                to: CGPoint(x: 237, y: 288),
                control: CGPoint(x: 200, y: 295)
            )
            pants.addCurve(
                to: CGPoint(x: 244, y: 396),
                control1: CGPoint(x: 245, y: 324),
                control2: CGPoint(x: 246, y: 362)
            )
            pants.addLine(to: CGPoint(x: 206, y: 396))
            pants.addCurve(
                to: CGPoint(x: 200, y: 336),
                control1: CGPoint(x: 204, y: 372),
                control2: CGPoint(x: 202, y: 352)
            )
            pants.addCurve(
                to: CGPoint(x: 193, y: 396),
                control1: CGPoint(x: 197, y: 354),
                control2: CGPoint(x: 195, y: 374)
            )
            pants.addLine(to: CGPoint(x: 154, y: 396))
            pants.addCurve(
                to: CGPoint(x: 163, y: 288),
                control1: CGPoint(x: 153, y: 362),
                control2: CGPoint(x: 155, y: 324)
            )
            pants.closeSubpath()
            context.fill(pants, with: .color(denimBase))
            // Cel-Shading Innenseite der Beine
            var innerShade = Path()
            innerShade.move(to: CGPoint(x: 200, y: 336))
            innerShade.addLine(to: CGPoint(x: 215, y: 336))
            innerShade.addLine(to: CGPoint(x: 218, y: 396))
            innerShade.addLine(to: CGPoint(x: 206, y: 396))
            innerShade.closeSubpath()
            context.fill(innerShade, with: .color(denimShade))
            strokeInk(pants, width: 3.0, in: context)
            // Faltenlinien (typischer Anime-Knick am Knie)
            drawStroke(
                [(176, 338), (186, 344), (173, 352)],
                color: ink.opacity(0.65),
                width: 2.2,
                in: context
            )
            drawStroke(
                [(224, 338), (214, 344), (227, 352)],
                color: ink.opacity(0.65),
                width: 2.2,
                in: context
            )
        }
    }
    // MARK: - Stiefel / Anime-Sneaker
    private func shoesOrBoots(in context: GraphicsContext) {
        if isGhost {
            var leftBoot = Path()
            leftBoot.move(to: CGPoint(x: 173, y: 386))
            leftBoot.addLine(to: CGPoint(x: 196, y: 386))
            leftBoot.addLine(to: CGPoint(x: 196, y: 424))
            leftBoot.addCurve(
                to: CGPoint(x: 120, y: 436),
                control1: CGPoint(x: 166, y: 434),
                control2: CGPoint(x: 140, y: 438)
            )
            leftBoot.addCurve(
                to: CGPoint(x: 173, y: 406),
                control1: CGPoint(x: 122, y: 414),
                control2: CGPoint(x: 148, y: 410)
            )
            leftBoot.closeSubpath()
            context.fill(leftBoot, with: .color(ghostWhite))
            strokeInk(leftBoot, width: 3.0, in: context)
            var rightBoot = Path()
            rightBoot.move(to: CGPoint(x: 204, y: 386))
            rightBoot.addLine(to: CGPoint(x: 227, y: 386))
            rightBoot.addCurve(
                to: CGPoint(x: 278, y: 424),
                control1: CGPoint(x: 252, y: 410),
                control2: CGPoint(x: 270, y: 414)
            )
            rightBoot.addCurve(
                to: CGPoint(x: 204, y: 424),
                control1: CGPoint(x: 258, y: 438),
                control2: CGPoint(x: 232, y: 434)
            )
            rightBoot.closeSubpath()
            context.fill(rightBoot, with: .color(ghostWhiteShade))
            strokeInk(rightBoot, width: 3.0, in: context)
        } else {
            // Linker Sneaker
            var leftShoe = Path()
            leftShoe.move(to: CGPoint(x: 154, y: 394))
            leftShoe.addLine(to: CGPoint(x: 193, y: 394))
            leftShoe.addLine(to: CGPoint(x: 193, y: 428))
            leftShoe.addCurve(
                to: CGPoint(x: 118, y: 432),
                control1: CGPoint(x: 162, y: 435),
                control2: CGPoint(x: 136, y: 436)
            )
            leftShoe.addCurve(
                to: CGPoint(x: 154, y: 394),
                control1: CGPoint(x: 118, y: 410),
                control2: CGPoint(x: 134, y: 400)
            )
            leftShoe.closeSubpath()
            context.fill(leftShoe, with: .color(.white))
            strokeInk(leftShoe, width: 3.0, in: context)
            // Rote Sneaker-Zunge & Sohle
            let leftStripe = Path(CGRect(x: 154, y: 402, width: 39, height: 9))
            context.fill(leftStripe, with: .color(crimson))
            drawStroke(
                [(120, 424), (192, 422)],
                color: ink,
                width: 2.2,
                in: context
            )
            // Rechter Sneaker
            var rightShoe = Path()
            rightShoe.move(to: CGPoint(x: 206, y: 394))
            rightShoe.addLine(to: CGPoint(x: 244, y: 394))
            rightShoe.addCurve(
                to: CGPoint(x: 280, y: 432),
                control1: CGPoint(x: 265, y: 402),
                control2: CGPoint(x: 280, y: 412)
            )
            rightShoe.addCurve(
                to: CGPoint(x: 206, y: 428),
                control1: CGPoint(x: 260, y: 436),
                control2: CGPoint(x: 236, y: 435)
            )
            rightShoe.closeSubpath()
            context.fill(rightShoe, with: .color(Color(white: 0.92)))
            strokeInk(rightShoe, width: 3.0, in: context)
            let rightStripe = Path(CGRect(x: 206, y: 402, width: 38, height: 9))
            context.fill(rightStripe, with: .color(crimson))
            drawStroke(
                [(207, 422), (278, 424)],
                color: ink,
                width: 2.2,
                in: context
            )
        }
    }
    // MARK: - Arme & Hände
    private func armsAndHands(
        skin: Color,
        shade: Color,
        swing: Double = 0,
        strikeReach: Double = 0,
        in context: GraphicsContext
    ) {
        let left = armContext(
            at: CGPoint(x: 165, y: 239),
            angle: swing,
            in: context
        )
        let right = armContext(
            at: CGPoint(x: 234, y: 239),
            angle: strikeReach - swing,
            in: context
        )
        if isGhost {
            // Linker Arm (dynamisch angewinkelt)
            var leftSleeve = Path()
            leftSleeve.move(to: CGPoint(x: 170, y: 226))
            leftSleeve.addQuadCurve(
                to: CGPoint(x: 140, y: 274),
                control: CGPoint(x: 152, y: 248)
            )
            leftSleeve.addLine(to: CGPoint(x: 155, y: 280))
            leftSleeve.addQuadCurve(
                to: CGPoint(x: 176, y: 246),
                control: CGPoint(x: 165, y: 262)
            )
            leftSleeve.closeSubpath()
            left.fill(leftSleeve, with: .color(ghostSuitBase))
            strokeInk(leftSleeve, width: 2.8, in: left)
            var leftGlove = Path()
            leftGlove.move(to: CGPoint(x: 140, y: 274))
            leftGlove.addQuadCurve(
                to: CGPoint(x: 112, y: 288),
                control: CGPoint(x: 122, y: 268)
            )
            leftGlove.addCurve(
                to: CGPoint(x: 136, y: 312),
                control1: CGPoint(x: 110, y: 302),
                control2: CGPoint(x: 122, y: 312)
            )
            leftGlove.addLine(to: CGPoint(x: 155, y: 280))
            leftGlove.closeSubpath()
            left.fill(leftGlove, with: .color(ghostWhite))
            strokeInk(leftGlove, width: 2.8, in: left)
            // Rechter Arm (nach außen gestreckt)
            var rightSleeve = Path()
            rightSleeve.move(to: CGPoint(x: 230, y: 226))
            rightSleeve.addQuadCurve(
                to: CGPoint(x: 268, y: 254),
                control: CGPoint(x: 250, y: 238)
            )
            rightSleeve.addLine(to: CGPoint(x: 258, y: 268))
            rightSleeve.addQuadCurve(
                to: CGPoint(x: 226, y: 244),
                control: CGPoint(x: 242, y: 256)
            )
            rightSleeve.closeSubpath()
            right.fill(rightSleeve, with: .color(ghostSuitBase))
            strokeInk(rightSleeve, width: 2.8, in: right)
            var rightGlove = Path()
            rightGlove.move(to: CGPoint(x: 268, y: 254))
            rightGlove.addQuadCurve(
                to: CGPoint(x: 306, y: 266),
                control: CGPoint(x: 294, y: 248)
            )
            rightGlove.addQuadCurve(
                to: CGPoint(x: 272, y: 284),
                control: CGPoint(x: 306, y: 286)
            )
            rightGlove.addLine(to: CGPoint(x: 258, y: 268))
            rightGlove.closeSubpath()
            right.fill(rightGlove, with: .color(ghostWhiteShade))
            strokeInk(rightGlove, width: 2.8, in: right)
        } else {
            // Linker Arm (T-Shirt-Ärmel + Unterarm)
            var leftArm = Path()
            leftArm.move(to: CGPoint(x: 162, y: 244))
            leftArm.addQuadCurve(
                to: CGPoint(x: 126, y: 276),
                control: CGPoint(x: 142, y: 258)
            )
            leftArm.addLine(to: CGPoint(x: 136, y: 285))
            leftArm.addQuadCurve(
                to: CGPoint(x: 168, y: 256),
                control: CGPoint(x: 152, y: 270)
            )
            leftArm.closeSubpath()
            left.fill(leftArm, with: .color(skin))
            strokeInk(leftArm, width: 2.8, in: left)
            // Stilisierte Anime-Hand links (locker gespreizte Finger)
            var leftHand = Path()
            leftHand.move(to: CGPoint(x: 126, y: 276))
            leftHand.addQuadCurve(
                to: CGPoint(x: 102, y: 272),
                control: CGPoint(x: 112, y: 269)
            )
            leftHand.addQuadCurve(
                to: CGPoint(x: 118, y: 282),
                control: CGPoint(x: 108, y: 279)
            )
            leftHand.addQuadCurve(
                to: CGPoint(x: 98, y: 292),
                control: CGPoint(x: 107, y: 286)
            )
            leftHand.addQuadCurve(
                to: CGPoint(x: 121, y: 292),
                control: CGPoint(x: 109, y: 296)
            )
            leftHand.addQuadCurve(
                to: CGPoint(x: 108, y: 307),
                control: CGPoint(x: 113, y: 300)
            )
            leftHand.addQuadCurve(
                to: CGPoint(x: 136, y: 285),
                control: CGPoint(x: 123, y: 306)
            )
            leftHand.closeSubpath()
            left.fill(leftHand, with: .color(skin))
            strokeInk(leftHand, width: 2.5, in: left)
            // Rechter Arm
            var rightArm = Path()
            rightArm.move(to: CGPoint(x: 236, y: 244))
            rightArm.addQuadCurve(
                to: CGPoint(x: 246, y: 294),
                control: CGPoint(x: 243, y: 268)
            )
            rightArm.addLine(to: CGPoint(x: 233, y: 296))
            rightArm.addQuadCurve(
                to: CGPoint(x: 224, y: 256),
                control: CGPoint(x: 228, y: 276)
            )
            rightArm.closeSubpath()
            right.fill(rightArm, with: .color(shade))
            strokeInk(rightArm, width: 2.8, in: right)
            // Rechte Hand
            var rightHand = Path()
            rightHand.move(to: CGPoint(x: 233, y: 296))
            rightHand.addLine(to: CGPoint(x: 246, y: 294))
            rightHand.addQuadCurve(
                to: CGPoint(x: 256, y: 324),
                control: CGPoint(x: 253, y: 308)
            )
            rightHand.addQuadCurve(
                to: CGPoint(x: 243, y: 312),
                control: CGPoint(x: 249, y: 320)
            )
            rightHand.addQuadCurve(
                to: CGPoint(x: 242, y: 330),
                control: CGPoint(x: 244, y: 322)
            )
            rightHand.addQuadCurve(
                to: CGPoint(x: 232, y: 312),
                control: CGPoint(x: 236, y: 324)
            )
            rightHand.closeSubpath()
            right.fill(rightHand, with: .color(shade))
            strokeInk(rightHand, width: 2.5, in: right)
        }
    }
    private func armContext(
        at pivot: CGPoint,
        angle: Double,
        in context: GraphicsContext
    ) -> GraphicsContext {
        var arm = context
        arm.translateBy(x: pivot.x, y: pivot.y)
        arm.rotate(by: .degrees(angle))
        arm.translateBy(x: -pivot.x, y: -pivot.y)
        return arm
    }
    // MARK: - Oberkörper & Hals mit Cel-Shading
    private func torso(
        skin: Color,
        shade: Color,
        sway: CGFloat,
        in context: GraphicsContext
    ) {
        // Hals
        var neck = Path()
        neck.move(to: CGPoint(x: 187, y: 204))
        neck.addLine(to: CGPoint(x: 213, y: 204))
        neck.addLine(to: CGPoint(x: 215, y: 226))
        neck.addLine(to: CGPoint(x: 185, y: 226))
        neck.closeSubpath()
        context.fill(neck, with: .color(skin))
        // Harter Anime-Kinnschatten auf dem Hals
        var neckShadow = Path()
        neckShadow.move(to: CGPoint(x: 187, y: 204))
        neckShadow.addLine(to: CGPoint(x: 213, y: 204))
        neckShadow.addLine(to: CGPoint(x: 214, y: 216))
        neckShadow.addQuadCurve(
            to: CGPoint(x: 186, y: 214),
            control: CGPoint(x: 200, y: 220)
        )
        neckShadow.closeSubpath()
        context.fill(neckShadow, with: .color(shade))
        strokeInk(neck, width: 2.8, in: context)
        if isGhost {
            var body = Path()
            body.move(to: CGPoint(x: 170, y: 223))
            body.addQuadCurve(
                to: CGPoint(x: 230, y: 223),
                control: CGPoint(x: 200, y: 218)
            )
            body.addCurve(
                to: CGPoint(x: 232, y: 288),
                control1: CGPoint(x: 232, y: 245),
                control2: CGPoint(x: 233, y: 266)
            )
            body.addQuadCurve(
                to: CGPoint(x: 168, y: 288),
                control: CGPoint(x: 200, y: 294)
            )
            body.addCurve(
                to: CGPoint(x: 170, y: 223),
                control1: CGPoint(x: 167, y: 266),
                control2: CGPoint(x: 168, y: 245)
            )
            body.closeSubpath()
            context.fill(body, with: .color(ghostSuitBase))
            // Brustmuskel-Highlight
            var chestHighlight = Path()
            chestHighlight.move(to: CGPoint(x: 176, y: 234))
            chestHighlight.addQuadCurve(
                to: CGPoint(x: 196, y: 236),
                control: CGPoint(x: 186, y: 232)
            )
            chestHighlight.addLine(to: CGPoint(x: 194, y: 258))
            chestHighlight.addQuadCurve(
                to: CGPoint(x: 175, y: 254),
                control: CGPoint(x: 184, y: 258)
            )
            chestHighlight.closeSubpath()
            context.fill(chestHighlight, with: .color(ghostSuitHighlight))
            strokeInk(body, width: 3.0, in: context)
            // Weißer Stehkragen
            var collar = Path()
            collar.move(to: CGPoint(x: 181, y: 217))
            collar.addQuadCurve(
                to: CGPoint(x: 219, y: 217),
                control: CGPoint(x: 200, y: 223)
            )
            collar.addLine(to: CGPoint(x: 216, y: 230))
            collar.addQuadCurve(
                to: CGPoint(x: 184, y: 230),
                control: CGPoint(x: 200, y: 235)
            )
            collar.closeSubpath()
            context.fill(collar, with: .color(ghostWhite))
            strokeInk(collar, width: 2.5, in: context)
            // Stilisiertes Geist-Emblem auf der Brust
            var emblem = Path()
            emblem.move(to: CGPoint(x: 190, y: 242))
            emblem.addLine(to: CGPoint(x: 212, y: 242))
            emblem.addLine(to: CGPoint(x: 204, y: 251))
            emblem.addLine(to: CGPoint(x: 212, y: 260))
            emblem.addLine(to: CGPoint(x: 190, y: 260))
            emblem.addLine(to: CGPoint(x: 196, y: 251))
            emblem.closeSubpath()
            if heading != .back {
                context.fill(emblem, with: .color(ghostWhite))
            }
            strokeInk(emblem, width: 1.8, in: context)
        } else {
            var shirt = Path()
            shirt.move(to: CGPoint(x: 164, y: 223))
            shirt.addQuadCurve(
                to: CGPoint(x: 236, y: 223),
                control: CGPoint(x: 200, y: 218)
            )
            shirt.addCurve(
                to: CGPoint(x: 238, y: 288),
                control1: CGPoint(x: 238, y: 245),
                control2: CGPoint(x: 239, y: 266)
            )
            shirt.addQuadCurve(
                to: CGPoint(x: 162, y: 288),
                control: CGPoint(x: 200, y: 295)
            )
            shirt.addCurve(
                to: CGPoint(x: 164, y: 223),
                control1: CGPoint(x: 161, y: 266),
                control2: CGPoint(x: 162, y: 245)
            )
            shirt.closeSubpath()
            context.fill(shirt, with: .color(shirtBase))
            // Harter Schatten rechts am T-Shirt
            var shirtShadow = Path()
            shirtShadow.move(to: CGPoint(x: 222, y: 223))
            shirtShadow.addLine(to: CGPoint(x: 236, y: 223))
            shirtShadow.addLine(to: CGPoint(x: 238, y: 288))
            shirtShadow.addLine(to: CGPoint(x: 225, y: 288))
            shirtShadow.closeSubpath()
            context.fill(shirtShadow, with: .color(shirtShade))
            strokeInk(shirt, width: 3.0, in: context)
            // Kragenlinie
            drawStroke(
                [(183, 222), (200, 232), (217, 222)],
                color: crimson,
                width: 3.0,
                in: context
            )
            // Rote Ärmel-Streifen
            let leftBand = Path(CGRect(x: 157, y: 240, width: 12, height: 7))
            context.fill(leftBand, with: .color(crimson))
            strokeInk(leftBand, width: 2.0, in: context)
            let rightBand = Path(CGRect(x: 231, y: 240, width: 12, height: 7))
            context.fill(rightBand, with: .color(crimson))
            strokeInk(rightBand, width: 2.0, in: context)
            // Modernes Anime-Brustlogo (Dreieck / Blitz)
            var logo = Path()
            logo.move(to: CGPoint(x: 192, y: 244))
            logo.addLine(to: CGPoint(x: 208, y: 244))
            logo.addLine(to: CGPoint(x: 200, y: 258))
            logo.closeSubpath()
            if heading != .back {
                context.fill(logo, with: .color(crimson))
            }
        }
    }
    private func turnedHead(skin: Color, in context: GraphicsContext) {
        let hairShade = Color.white.opacity(isGhost ? 0.65 : 0.30)
        if heading == .side {
            let profile = Path { path in
                path.move(to: CGPoint(x: 177, y: 150))
                path.addQuadCurve(
                    to: CGPoint(x: 234, y: 150),
                    control: CGPoint(x: 219, y: 127)
                )
                path.addLines([
                    CGPoint(x: 242, y: 177), CGPoint(x: 255, y: 187),
                    CGPoint(x: 242, y: 194), CGPoint(x: 241, y: 207),
                    CGPoint(x: 218, y: 222), CGPoint(x: 187, y: 208),
                    CGPoint(x: 176, y: 184),
                ])
                path.closeSubpath()
            }
            context.fill(profile, with: .color(skin))
            strokeInk(profile, width: 3, in: context)
        }
        if hair.style != .spiky {
            if heading == .back {
                let crown = Path(
                    roundedRect: CGRect(x: 153, y: 120, width: 94, height: 97),
                    cornerRadius: 35
                )
                context.fill(crown, with: .color(hairColor))
                strokeInk(crown, width: 3, in: context)
            }
            drawCustomHair(sway: 0, in: context)
        } else {
            let hair = Path { path in
                let side = heading == .side
                path.move(to: CGPoint(x: 145, y: 160))
                path.addLines([
                    CGPoint(x: 137, y: 123), CGPoint(x: 159, y: 135),
                    CGPoint(x: 153, y: 100), CGPoint(x: 188, y: 121),
                    CGPoint(x: 203, y: 92), CGPoint(x: 225, y: 124),
                    CGPoint(x: 249, y: 110), CGPoint(x: 259, y: 152),
                    CGPoint(x: 246, y: side ? 174 : 195),
                    CGPoint(x: 227, y: side ? 155 : 207),
                    CGPoint(x: 211, y: side ? 178 : 216),
                    CGPoint(x: 191, y: 207), CGPoint(x: 168, y: 215),
                    CGPoint(x: 172, y: 195), CGPoint(x: 149, y: 203),
                ])
                path.closeSubpath()
            }
            context.fill(hair, with: .color(hairColor))
            strokeInk(hair, width: 3, in: context)
            drawStroke(
                [(154, 151), (182, 146), (199, 157), (216, 145), (240, 150)],
                color: hairShade,
                width: 5,
                in: context
            )
        }
        if heading == .side {
            let eye = Path(
                ellipseIn: CGRect(x: 229, y: 173, width: 10, height: 12)
            )
            context.fill(eye, with: .color(isGhost ? ectoGreen : eyeNormalTop))
            strokeInk(eye, width: 1.8, in: context)
            context.fill(
                Path(ellipseIn: CGRect(x: 234, y: 174, width: 3, height: 4)),
                with: .color(.white)
            )
            drawStroke(
                [(234, 202), (242, 201)],
                color: ink,
                width: 2,
                in: context
            )
        }
    }
    // MARK: - Stilisierter Anime-Kopf, Augen & Frisur
    private func head(
        skin: Color,
        shade: Color,
        sway: CGFloat,
        in context: GraphicsContext
    ) {
        // 1. Ohr
        let earX: CGFloat = isGhost ? 147 : 239
        let ear = Path(
            ellipseIn: CGRect(x: earX, y: 166, width: 15, height: 23)
        )
        context.fill(ear, with: .color(shade))
        strokeInk(ear, width: 2.6, in: context)
        // 2. Scharfes Anime-Gesicht (markante Wangenknochen + spitzes Kinn)
        var face = Path()
        face.move(to: CGPoint(x: 155, y: 150))
        face.addQuadCurve(
            to: CGPoint(x: 241, y: 150),
            control: CGPoint(x: 198, y: 144)
        )
        face.addLine(to: CGPoint(x: 238, y: 184))
        face.addQuadCurve(
            to: CGPoint(x: 200, y: 215),
            control: CGPoint(x: 226, y: 204)
        )
        face.addQuadCurve(
            to: CGPoint(x: 158, y: 184),
            control: CGPoint(x: 172, y: 204)
        )
        face.closeSubpath()
        context.fill(face, with: .color(skin))
        // Pony-Schatten auf der Stirn (typisches Anime-Detail)
        var browShadow = Path()
        browShadow.move(to: CGPoint(x: 156, y: 150))
        browShadow.addLine(to: CGPoint(x: 240, y: 150))
        browShadow.addLine(to: CGPoint(x: 239, y: 168))
        browShadow.addQuadCurve(
            to: CGPoint(x: 200, y: 172),
            control: CGPoint(x: 220, y: 165)
        )
        browShadow.addQuadCurve(
            to: CGPoint(x: 157, y: 167),
            control: CGPoint(x: 178, y: 165)
        )
        browShadow.closeSubpath()
        context.fill(browShadow, with: .color(shade.opacity(0.65)))
        strokeInk(face, width: 3.0, in: context)
        // 3. Anime-Blush (sanfte Wangenstriche)
        drawStroke(
            [(166, 188), (171, 184)],
            color: blushColor.opacity(0.75),
            width: 2.0,
            in: context
        )
        drawStroke(
            [(172, 189), (177, 185)],
            color: blushColor.opacity(0.75),
            width: 2.0,
            in: context
        )
        drawStroke(
            [(221, 188), (226, 184)],
            color: blushColor.opacity(0.75),
            width: 2.0,
            in: context
        )
        drawStroke(
            [(227, 189), (232, 185)],
            color: blushColor.opacity(0.75),
            width: 2.0,
            in: context
        )
        // 4. Ausdrucksstarke Anime-Augen (inkl. Blinzeln)
        let blinkCycle = time.truncatingRemainder(dividingBy: 4.2)
        let isBlinking = !isGhost && blinkCycle > 4.02
        drawAnimeEye(
            center: CGPoint(x: 178, y: 175),
            isLeft: true,
            isBlinking: isBlinking,
            in: context
        )
        drawAnimeEye(
            center: CGPoint(x: 218, y: 175),
            isLeft: false,
            isBlinking: isBlinking,
            in: context
        )
        // 5. Markante Anime-Augenbrauen (leicht entschlossen)
        drawStroke(
            [(165, 161), (189, 165)],
            color: ink,
            width: 2.8,
            in: context
        )
        drawStroke(
            [(231, 161), (207, 165)],
            color: ink,
            width: 2.8,
            in: context
        )
        // 6. Feine Anime-Nase & selbstbewusstes Grinsen
        drawStroke(
            [(197, 184), (194, 190), (199, 191)],
            color: ink,
            width: 2.0,
            in: context
        )
        var mouth = Path()
        mouth.move(to: CGPoint(x: 189, y: 200))
        mouth.addQuadCurve(
            to: CGPoint(x: 209, y: 199),
            control: CGPoint(x: 199, y: 205)
        )
        context.stroke(
            mouth,
            with: .color(ink),
            style: StrokeStyle(lineWidth: 2.3, lineCap: .round)
        )
        // 7. Vordere & Obere Anime-Stachelfrisur
        drawFrontHair(sway: sway, in: context)
    }
    private func drawAnimeEye(
        center: CGPoint,
        isLeft: Bool,
        isBlinking: Bool,
        in context: GraphicsContext
    ) {
        if isBlinking {
            var closed = Path()
            closed.move(to: CGPoint(x: center.x - 11, y: center.y + 2))
            closed.addQuadCurve(
                to: CGPoint(x: center.x + 11, y: center.y + 2),
                control: CGPoint(x: center.x, y: center.y + 6)
            )
            context.stroke(
                closed,
                with: .color(ink),
                style: StrokeStyle(lineWidth: 2.8, lineCap: .round)
            )
            return
        }
        // Sklera (Augenweiß)
        let eyeRect = CGRect(
            x: center.x - 11,
            y: center.y - 8,
            width: 22,
            height: 17
        )
        let sclera = Path(roundedRect: eyeRect, cornerRadius: 7)
        context.fill(sclera, with: .color(.white))
        // Iris mit Verlauf
        let irisRect = CGRect(
            x: center.x - 7.5,
            y: center.y - 7,
            width: 15,
            height: 15
        )
        let iris = Path(ellipseIn: irisRect)
        let topCol = isGhost ? eyeGhostTop : eyeNormalTop
        let botCol = isGhost ? eyeGhostBottom : eyeNormalBottom
        context.fill(
            iris,
            with: .linearGradient(
                Gradient(colors: [topCol, botCol]),
                startPoint: CGPoint(x: center.x, y: irisRect.minY),
                endPoint: CGPoint(x: center.x, y: irisRect.maxY)
            )
        )
        // Pupille
        let pupil = Path(
            ellipseIn: CGRect(
                x: center.x - 3.5,
                y: center.y - 3,
                width: 7,
                height: 7
            )
        )
        context.fill(pupil, with: .color(ink))
        // Große + kleine Anime-Lichtreflexe (Catchlights)
        let bigShine = Path(
            ellipseIn: CGRect(
                x: center.x - 5.5,
                y: center.y - 5.5,
                width: 5.5,
                height: 5.5
            )
        )
        context.fill(bigShine, with: .color(.white))
        let smallShine = Path(
            ellipseIn: CGRect(
                x: center.x + 2,
                y: center.y + 1.5,
                width: 2.8,
                height: 2.8
            )
        )
        context.fill(smallShine, with: .color(.white.opacity(0.9)))
        // Kräftiger oberer Anime-Wimpernstrich
        var upperLash = Path()
        let dir: CGFloat = isLeft ? -1 : 1
        upperLash.move(to: CGPoint(x: center.x + 12 * dir, y: center.y - 4))
        upperLash.addQuadCurve(
            to: CGPoint(x: center.x - 11 * dir, y: center.y - 6),
            control: CGPoint(x: center.x, y: center.y - 11)
        )
        context.stroke(
            upperLash,
            with: .color(ink),
            style: StrokeStyle(lineWidth: 3.4, lineCap: .round)
        )
        // Feiner unterer Lidstrich
        var lowerLash = Path()
        lowerLash.move(to: CGPoint(x: center.x - 7, y: center.y + 9))
        lowerLash.addQuadCurve(
            to: CGPoint(x: center.x + 7, y: center.y + 9),
            control: CGPoint(x: center.x, y: center.y + 10.5)
        )
        context.stroke(
            lowerLash,
            with: .color(ink.opacity(0.7)),
            style: StrokeStyle(lineWidth: 1.6, lineCap: .round)
        )
    }
    private func drawFrontHair(sway: CGFloat, in context: GraphicsContext) {
        if hair.style != .spiky {
            drawCustomHair(sway: sway, in: context)
            return
        }
        let hairHighlight = Color.white.opacity(isGhost ? 0.85 : 0.28)
        var hair = Path()
        // Linke Kotelette
        hair.move(to: CGPoint(x: 155, y: 178))
        hair.addQuadCurve(
            to: CGPoint(x: 141 + sway * 0.5, y: 146),
            control: CGPoint(x: 143, y: 162)
        )
        // Spitze 1 (Links oben)
        hair.addQuadCurve(
            to: CGPoint(x: 162 + sway * 1.1, y: 92),
            control: CGPoint(x: 146, y: 115)
        )
        hair.addQuadCurve(
            to: CGPoint(x: 180 + sway * 0.8, y: 112),
            control: CGPoint(x: 170, y: 102)
        )
        // Spitze 2 (Große zentrale Anime-Spitze)
        hair.addQuadCurve(
            to: CGPoint(x: 198 + sway * 1.3, y: 72),
            control: CGPoint(x: 186, y: 88)
        )
        hair.addQuadCurve(
            to: CGPoint(x: 215 + sway * 0.8, y: 108),
            control: CGPoint(x: 207, y: 90)
        )
        // Spitze 3 (Rechts oben)
        hair.addQuadCurve(
            to: CGPoint(x: 244 + sway * 1.1, y: 92),
            control: CGPoint(x: 230, y: 98)
        )
        hair.addQuadCurve(
            to: CGPoint(x: 256 + sway * 0.5, y: 148),
            control: CGPoint(x: 255, y: 118)
        )
        // Rechte Kotelette
        hair.addQuadCurve(
            to: CGPoint(x: 241, y: 178),
            control: CGPoint(x: 252, y: 164)
        )
        hair.addQuadCurve(
            to: CGPoint(x: 232, y: 154),
            control: CGPoint(x: 238, y: 164)
        )
        // Drei scharfe Pony-Strähnen über der Stirn
        hair.addQuadCurve(
            to: CGPoint(x: 218, y: 167),
            control: CGPoint(x: 226, y: 160)
        )
        hair.addQuadCurve(
            to: CGPoint(x: 212, y: 154),
            control: CGPoint(x: 215, y: 160)
        )
        hair.addQuadCurve(
            to: CGPoint(x: 197, y: 170),
            control: CGPoint(x: 205, y: 162)
        )
        hair.addQuadCurve(
            to: CGPoint(x: 189, y: 154),
            control: CGPoint(x: 193, y: 162)
        )
        hair.addQuadCurve(
            to: CGPoint(x: 174, y: 166),
            control: CGPoint(x: 181, y: 160)
        )
        hair.addQuadCurve(
            to: CGPoint(x: 164, y: 154),
            control: CGPoint(x: 168, y: 160)
        )
        hair.closeSubpath()
        context.fill(hair, with: .color(hairColor))
        // Typisches Anime-Haar-Highlight (Zickzack-Glanzkranz)
        var shine = Path()
        shine.move(to: CGPoint(x: 164 + sway * 0.6, y: 126))
        shine.addLine(to: CGPoint(x: 176 + sway * 0.6, y: 132))
        shine.addLine(to: CGPoint(x: 188 + sway * 0.6, y: 122))
        shine.addLine(to: CGPoint(x: 202 + sway * 0.6, y: 130))
        shine.addLine(to: CGPoint(x: 216 + sway * 0.6, y: 121))
        shine.addLine(to: CGPoint(x: 230 + sway * 0.6, y: 129))
        context.stroke(
            shine,
            with: .color(hairHighlight),
            style: StrokeStyle(
                lineWidth: 4.5,
                lineCap: .round,
                lineJoin: .round
            )
        )
        strokeInk(hair, width: 3.0, in: context)
    }
    // MARK: - Zeichen-Helfer
    private func strokeInk(
        _ path: Path,
        width: CGFloat,
        in context: GraphicsContext
    ) {
        context.stroke(
            path,
            with: .color(ink),
            style: StrokeStyle(
                lineWidth: width,
                lineCap: .round,
                lineJoin: .round
            )
        )
    }
    private func drawStroke(
        _ points: [(CGFloat, CGFloat)],
        color: Color,
        width: CGFloat,
        in context: GraphicsContext
    ) {
        guard let first = points.first else { return }
        var path = Path()
        path.move(to: CGPoint(x: first.0, y: first.1))
        for pt in points.dropFirst() {
            path.addLine(to: CGPoint(x: pt.0, y: pt.1))
        }
        context.stroke(
            path,
            with: .color(color),
            style: StrokeStyle(
                lineWidth: width,
                lineCap: .round,
                lineJoin: .round
            )
        )
    }
}
// MARK: - Interaktive Vorschau
#Preview {
    struct PreviewWrapper: View {
        @State private var isGhost = false
        @State private var portalOpen = true
        @State private var started: Date?
        var body: some View {
            VStack(spacing: 20) {
                GhostStage(
                    isGhost: isGhost,
                    portalOpen: portalOpen,
                    transformationStarted: started
                )
                .frame(width: 340, height: 425)
                HStack(spacing: 16) {
                    Button("Verwandeln") {
                        started = .now
                        isGhost.toggle()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.ghostMint)
                    Toggle("Portal", isOn: $portalOpen)
                        .labelsHidden()
                }
            }
            .padding()
            .background(Color.backgroundColor)
        }
    }
    return PreviewWrapper()
}
