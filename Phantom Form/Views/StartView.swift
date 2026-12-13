//
//  StartView.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import SwiftUI

struct StartView: View {

    let onStart: () -> Void

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    @Environment(\.scenePhase)
    private var scenePhase

    @State private var startDate = Date()

    // MARK: - Animation State

    private var animationPaused: Bool {
        reduceMotion || scenePhase != .active
    }

    // MARK: - Body

    var body: some View {
        GeometryReader { geometry in

            let isLandscape =
                geometry.size.width > geometry.size.height

            let portalSize = max(
                0,
                min(
                    geometry.size.width * 0.85,
                    geometry.size.height * (isLandscape ? 0.65 : 0.48),
                    420
                )
            )

            Button(action: onStart) {

                ZStack {

                    LinearGradient.phantomBackground
                        .ignoresSafeArea()

                    TimelineView(
                        .animation(
                            minimumInterval: 1.0 / 30.0,
                            paused: animationPaused
                        )
                    ) { context in

                        let time =
                            reduceMotion
                            ? 0
                            : max(
                                0,
                                context.date.timeIntervalSince(
                                    startDate
                                )
                            )

                        VStack(
                            spacing: isLandscape ? 12 : 44
                        ) {

                            portal(
                                size: portalSize,
                                time: time
                            )

                            startPrompt(time: time)
                        }
                        .padding(.horizontal, 24)
                        .padding(.vertical, 12)
                    }
                }
                .frame(
                    maxWidth: .infinity,
                    maxHeight: .infinity
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Spiel starten")
            .accessibilityHint("Öffnet das Hauptmenü")
        }
        .onAppear {
            startDate = .now
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Portal

    private func portal(
        size: CGFloat,
        time: TimeInterval
    ) -> some View {

        let pulse = CGFloat(sin(time * 1.2))

        return ZStack {

            portalParticles(
                size: size,
                time: time
            )

            portalRings(
                size: size,
                time: time
            )

            PhantomFormGreenTitle()
                .frame(maxWidth: size * 0.94)
                .scaleEffect(1 + pulse * 0.018)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    // MARK: - Portal Rings

    private func portalRings(
        size: CGFloat,
        time: TimeInterval
    ) -> some View {

        ZStack {

            // Outer boundary

            Circle()
                .strokeBorder(
                    Color.ghostBorder,
                    lineWidth: 1
                )
                .frame(
                    width: size * 0.96,
                    height: size * 0.96
                )

            // Primary portal ring

            ZStack {

                Circle()
                    .trim(from: 0.02, to: 0.48)
                    .stroke(
                        LinearGradient.ghostEnergy,
                        style: StrokeStyle(
                            lineWidth: 3,
                            lineCap: .round
                        )
                    )

                Circle()
                    .trim(from: 0.58, to: 0.92)
                    .stroke(
                        LinearGradient.ghostEnergy,
                        style: StrokeStyle(
                            lineWidth: 3,
                            lineCap: .round
                        )
                    )
            }
            .frame(
                width: size * 0.86,
                height: size * 0.86
            )
            .rotationEffect(.degrees(time * 8))

            // Secondary portal ring

            Circle()
                .trim(from: 0.08, to: 0.72)
                .stroke(
                    Color.ghostCyan.opacity(0.45),
                    style: StrokeStyle(
                        lineWidth: 1.5,
                        lineCap: .round
                    )
                )
                .frame(
                    width: size * 0.75,
                    height: size * 0.75
                )
                .rotationEffect(.degrees(-time * 12))

            // Inner energy ring

            Circle()
                .strokeBorder(
                    Color.ghostMint.opacity(0.18),
                    style: StrokeStyle(
                        lineWidth: 1,
                        dash: [3, 8]
                    )
                )
                .frame(
                    width: size * 0.64,
                    height: size * 0.64
                )
                .rotationEffect(.degrees(time * 4))
        }
    }

    // MARK: - Portal Particles

    private func portalParticles(
        size: CGFloat,
        time: TimeInterval
    ) -> some View {

        Canvas { context, canvasSize in

            let center = CGPoint(
                x: canvasSize.width / 2,
                y: canvasSize.height / 2
            )

            for index in 0..<18 {

                let phase = Double(index) * 2.39996

                let angle = phase + time * 0.12

                let radius =
                    size * 0.46
                    + CGFloat(sin(time * 0.8 + phase))
                    * size * 0.025

                let x =
                    center.x
                    + CGFloat(cos(angle)) * radius

                let y =
                    center.y
                    + CGFloat(sin(angle)) * radius

                let particleSize: CGFloat =
                    index.isMultiple(of: 3) ? 3 : 1.5

                let opacity =
                    0.25 + 0.45 * (sin(time * 1.2 + phase) + 1) / 2

                let rect = CGRect(
                    x: x - particleSize / 2,
                    y: y - particleSize / 2,
                    width: particleSize,
                    height: particleSize
                )

                let color: Color =
                    index.isMultiple(of: 3)
                    ? .ghostCyan
                    : .ghostMint

                context.fill(
                    Path(ellipseIn: rect),
                    with: .color(
                        color.opacity(opacity)
                    )
                )
            }
        }
        .frame(width: size, height: size)
        .allowsHitTesting(false)
    }

    // MARK: - Start Prompt

    private func startPrompt(
        time: TimeInterval
    ) -> some View {

        let pulse =
            reduceMotion
            ? 1
            : 0.8 + sin(time * 1.6) * 0.2

        return HStack(spacing: 12) {

            promptLine

            Text("PRESS TO START")
                .font(.subheadline.weight(.black))
                .tracking(3)
                .foregroundStyle(Color.ghostMint)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            promptLine
        }
        .opacity(pulse)
    }

    // MARK: - Decorative Line

    private var promptLine: some View {
        Rectangle()
            .fill(LinearGradient.ghostEnergy)
            .frame(width: 24, height: 1)
            .opacity(0.5)
            .accessibilityHidden(true)
    }
}

// MARK: - Previews

#Preview("Portrait") {
    StartView {}
}

#Preview("Landscape", traits: .landscapeLeft) {
    StartView {}
}
