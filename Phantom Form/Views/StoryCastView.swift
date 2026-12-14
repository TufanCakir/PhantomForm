//
//  StoryCastView.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 14.12.26.
//

import SwiftUI

struct StoryCastView: View {
    let characters: [AdventureData.StoryCharacter]
    let mikaHair: HairAppearance

    var body: some View {
        VStack(spacing: 14) {
            if characters.isEmpty {
                Text("No main characters available")
                    .foregroundStyle(Color.secondaryText)
            }

            ForEach(characters) { character in
                StoryCharacterCard(
                    character: character,
                    mikaHair: mikaHair
                )
            }
        }
    }
}

private struct StoryCharacterCard: View {
    let character: AdventureData.StoryCharacter
    let mikaHair: HairAppearance

    private var accent: Color { Color(hex: character.accent) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack {
                RadialGradient(
                    colors: [accent.opacity(0.23), .backgroundColor],
                    center: .center,
                    startRadius: 2,
                    endRadius: 150
                )

                StoryCharacterPortrait(character: character, mikaHair: mikaHair)
            }
            .frame(height: 148)
            .clipShape(.rect(cornerRadius: 10))
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(character.fullName.uppercased())
                    .font(.title2.weight(.black))
                    .foregroundStyle(Color.titleColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)

                Text(character.title.uppercased())
                    .font(.caption.weight(.semibold))
                    .tracking(2)
                    .foregroundStyle(accent)
            }
            Text(character.description)
                .font(.subheadline)
                .foregroundStyle(Color.primaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.ghostSurface, in: .rect(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(accent.opacity(0.30))
                .allowsHitTesting(false)
        }
    }
}

struct StoryCharacterPortrait: View {
    let character: AdventureData.StoryCharacter
    let mikaHair: HairAppearance

    var body: some View {
        if character.portrait == .mika {
            GeometryReader { geometry in
                let scale =
                    min(geometry.size.width / 288, geometry.size.height / 370)
                    * 0.88
                MikaSpriteArtwork(
                    isGhost: false,
                    heading: .front,
                    walkFrame: nil,
                    strike: nil,
                    hair: mikaHair
                )
                .scaleEffect(scale)
                .frame(width: geometry.size.width, height: geometry.size.height)
            }
        } else {
            StorySpiritPortrait(
                portrait: character.portrait,
                accent: Color(hex: character.accent)
            )
        }
    }
}

struct StorySpiritPortrait: View {
    let portrait: AdventureData.StoryCharacter.Portrait
    let accent: Color

    var body: some View {
        Canvas { rawContext, size in
            var context = rawContext
            let scale = min(size.width / 220, size.height / 150)
            context.translateBy(
                x: (size.width - 220 * scale) / 2,
                y: (size.height - 150 * scale) / 2
            )
            context.scaleBy(x: scale, y: scale)

            switch portrait {
            case .mika: break
            case .anima: drawAnima(in: context)
            case .umbra: drawUmbra(in: context)
            case .nox: drawNox(in: context)
            case .sonus: drawSonus(in: context)
            }
        }
    }

    private func drawAnima(in context: GraphicsContext) {
        for rect in [
            CGRect(x: 67, y: 29, width: 86, height: 83),
            CGRect(x: 58, y: 20, width: 104, height: 101),
        ] {
            context.stroke(
                Path(ellipseIn: rect),
                with: .color(accent.opacity(0.35)),
                style: StrokeStyle(lineWidth: 1, dash: [8, 5])
            )
        }

        let spirit = Path { path in
            path.move(to: CGPoint(x: 110, y: 14))
            path.addQuadCurve(
                to: CGPoint(x: 144, y: 62),
                control: CGPoint(x: 147, y: 26)
            )
            path.addQuadCurve(
                to: CGPoint(x: 114, y: 126),
                control: CGPoint(x: 143, y: 101)
            )
            path.addQuadCurve(
                to: CGPoint(x: 96, y: 137),
                control: CGPoint(x: 103, y: 137)
            )
            path.addQuadCurve(
                to: CGPoint(x: 99, y: 105),
                control: CGPoint(x: 101, y: 120)
            )
            path.addQuadCurve(
                to: CGPoint(x: 78, y: 67),
                control: CGPoint(x: 77, y: 91)
            )
            path.addQuadCurve(
                to: CGPoint(x: 110, y: 14),
                control: CGPoint(x: 72, y: 38)
            )
            path.closeSubpath()
        }
        context.fill(
            spirit,
            with: .linearGradient(
                Gradient(colors: [
                    .white, accent.opacity(0.75), accent.opacity(0.18),
                ]),
                startPoint: CGPoint(x: 99, y: 24),
                endPoint: CGPoint(x: 128, y: 140)
            )
        )
        context.stroke(spirit, with: .color(accent), lineWidth: 1.5)
        line([(98, 57), (103, 55)], width: 3, color: .phantomBlue, in: context)
        line(
            [(117, 55), (122, 57)],
            width: 3,
            color: .phantomBlue,
            in: context
        )
        polygon(
            [(110, 75), (116, 84), (110, 93), (104, 84)],
            fill: .white.opacity(0.9),
            in: context
        )
        line(
            [(64, 87), (57, 78), (60, 69)],
            width: 1.5,
            color: accent,
            in: context
        )
        line(
            [(157, 90), (165, 82), (162, 73)],
            width: 1.5,
            color: accent,
            in: context
        )
    }

    private func drawUmbra(in context: GraphicsContext) {
        line(
            [(47, 134), (57, 101), (37, 88)],
            width: 2,
            color: accent.opacity(0.38),
            in: context
        )
        line(
            [(170, 134), (161, 98), (187, 83)],
            width: 2,
            color: accent.opacity(0.38),
            in: context
        )
        polygon(
            [
                (47, 135), (70, 91), (81, 69), (83, 40), (115, 13), (147, 38),
                (153, 71), (165, 92), (178, 135), (136, 124), (110, 141),
                (83, 126),
            ],
            fill: .phantomBlue,
            border: accent,
            in: context
        )
        polygon(
            [(63, 135), (82, 88), (98, 81), (128, 83), (158, 113), (168, 137)],
            fill: .backgroundColor,
            in: context
        )
        polygon(
            [(84, 55), (112, 31), (139, 49), (137, 82), (116, 96), (89, 80)],
            fill: .backgroundColor,
            border: accent.opacity(0.8),
            in: context
        )
        polygon(
            [(91, 56), (111, 63), (103, 69), (94, 64)],
            fill: accent,
            in: context
        )
        polygon(
            [(119, 62), (135, 53), (132, 65), (124, 69)],
            fill: .white,
            in: context
        )
        line(
            [(68, 109), (100, 103), (125, 117), (147, 104)],
            width: 2,
            color: accent,
            in: context
        )
        line(
            [(112, 82), (119, 77)],
            width: 1.5,
            color: accent.opacity(0.65),
            in: context
        )
    }

    private func drawNox(in context: GraphicsContext) {
        context.stroke(
            Path(ellipseIn: CGRect(x: 53, y: 14, width: 114, height: 116)),
            with: .color(accent.opacity(0.28)),
            lineWidth: 1.4
        )
        polygon(
            [
                (40, 128), (54, 91), (77, 78), (94, 88), (126, 88), (146, 77),
                (169, 91), (181, 128), (141, 120), (111, 141), (85, 121),
            ],
            fill: .phantomBlue,
            border: accent,
            in: context
        )
        polygon(
            [
                (72, 81), (97, 102), (111, 129), (125, 102), (147, 80),
                (138, 119),
                (111, 141), (81, 120),
            ],
            fill: .backgroundColor,
            border: accent.opacity(0.85),
            in: context
        )
        polygon(
            [
                (84, 50), (91, 44), (130, 44), (139, 53), (133, 80), (111, 96),
                (90, 81),
            ],
            fill: .ghostSurfaceElevated,
            border: accent,
            in: context
        )
        polygon(
            [
                (78, 20), (100, 36), (110, 12), (121, 34), (145, 19), (138, 52),
                (84, 52),
            ],
            fill: accent,
            in: context
        )
        polygon(
            [(101, 42), (108, 34), (116, 42), (108, 48)],
            fill: .backgroundColor,
            in: context
        )
        line(
            [(94, 65), (104, 68)],
            width: 2.8,
            color: .ghostWhite,
            in: context
        )
        line(
            [(116, 68), (128, 64)],
            width: 2.8,
            color: .ghostWhite,
            in: context
        )
        line(
            [(101, 81), (111, 85), (121, 79)],
            width: 1.5,
            color: accent.opacity(0.55),
            in: context
        )
    }

    private func drawSonus(in context: GraphicsContext) {
        for offset in [0.0, 9.0, 18.0] {
            let wave = Path { path in
                path.move(to: CGPoint(x: 65 - offset, y: 44 - offset * 0.4))
                path.addQuadCurve(
                    to: CGPoint(x: 62 - offset, y: 98 + offset * 0.4),
                    control: CGPoint(x: 45 - offset, y: 72)
                )
                path.move(to: CGPoint(x: 155 + offset, y: 44 - offset * 0.4))
                path.addQuadCurve(
                    to: CGPoint(x: 158 + offset, y: 98 + offset * 0.4),
                    control: CGPoint(x: 175 + offset, y: 72)
                )
            }
            context.stroke(
                wave,
                with: .color(accent.opacity(0.76 - offset / 36)),
                style: StrokeStyle(lineWidth: 2, lineCap: .round)
            )
        }
        polygon(
            [
                (61, 130), (81, 98), (94, 87), (127, 87), (145, 100),
                (160, 130),
                (129, 123), (111, 139), (91, 126),
            ],
            fill: .ghostSurfaceElevated,
            border: accent,
            in: context
        )
        polygon(
            [
                (79, 45), (97, 24), (125, 24), (143, 45), (138, 78), (128, 92),
                (94, 92), (82, 78),
            ],
            fill: .phantomBlue,
            border: accent,
            in: context
        )
        for x in [79.0, 141.0] {
            let pad = Path(
                ellipseIn: CGRect(x: x - 8, y: 51, width: 16, height: 29)
            )
            context.fill(pad, with: .color(accent))
            context.stroke(pad, with: .color(.backgroundColor), lineWidth: 2.5)
        }
        polygon(
            [(91, 47), (129, 47), (133, 73), (122, 80), (98, 80), (88, 72)],
            fill: .backgroundColor,
            border: accent.opacity(0.65),
            in: context
        )
        line(
            [
                (93, 65), (100, 65), (104, 57), (111, 73), (117, 59), (122, 65),
                (128, 65),
            ],
            width: 2,
            color: accent,
            in: context
        )
        line(
            [(94, 108), (110, 118), (128, 108)],
            width: 2,
            color: accent,
            in: context
        )
    }

    private func polygon(
        _ points: [(CGFloat, CGFloat)],
        fill: Color,
        border: Color? = nil,
        in context: GraphicsContext
    ) {
        var path = Path()
        path.addLines(points.map { CGPoint(x: $0.0, y: $0.1) })
        path.closeSubpath()
        context.fill(path, with: .color(fill))
        if let border {
            context.stroke(
                path,
                with: .color(border),
                style: StrokeStyle(lineWidth: 1.5, lineJoin: .round)
            )
        }
    }

    private func line(
        _ points: [(CGFloat, CGFloat)],
        width: CGFloat,
        color: Color,
        in context: GraphicsContext
    ) {
        var path = Path()
        path.addLines(points.map { CGPoint(x: $0.0, y: $0.1) })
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
