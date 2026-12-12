//
//  AdventureView.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import SpriteKit
import SwiftUI

struct AdventureView: View {
    var startingLevel = 0
    var skin = MikaSkin.classic
    let onExit: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var scene: AdventureScene?
    @State private var status: AdventureScene.Status?
    @State private var playerName = ""
    @State private var loadError: String?
    @State private var showLab = false

    var body: some View {
        ZStack {
            Color(red: 0.035, green: 0.055, blue: 0.09)
                .ignoresSafeArea()

            if let scene, let status {
                SpriteView(
                    scene: scene,
                    isPaused: showLab || scenePhase != .active
                )
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .accessibilityHidden(true)

                VStack(spacing: 10) {
                    HStack {
                        Button("Start", systemImage: "chevron.left") {
                            onExit()
                        }
                        Spacer()
                        Button("Labor", systemImage: "flask") { showLab = true }
                    }
                    .buttonStyle(.bordered)
                    .tint(.white)

                    AdventureHUD(status: status, playerName: playerName)
                        .padding(12)
                        .background(
                            .black.opacity(0.65),
                            in: .rect(cornerRadius: 16)
                        )

                    Spacer(minLength: 0)

                    AdventureControls(scene: scene, status: status)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .frame(maxWidth: 700)

                if status.phase != .playing {
                    result(status.phase, retry: { scene.retry() })
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(.black.opacity(0.45))
                }
            } else if let loadError {
                VStack(spacing: 12) {
                    Text(loadError)
                        .multilineTextAlignment(.center)
                    Button("Erneut laden") { load() }
                        .buttonStyle(.borderedProminent)
                    Button("Zurück zum Start") { onExit() }
                }
                .padding()
            } else {
                ProgressView()
            }
        }
        .foregroundStyle(.white)
        .tint(Color(red: 0.53, green: 1, blue: 0.77))
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showLab) {
            ContentView(onExit: { showLab = false })
        }
        .task {
            if let scene {
                scene.onStatus = { status = $0 }
                status = scene.status
            } else {
                load()
            }
        }
        .onDisappear {
            scene?.onStatus = nil
            scene?.movement = .zero
        }
        .onChange(of: showLab) { _, isPresented in
            if isPresented { scene?.movement = .zero }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { scene?.movement = .zero }
        }
    }

    private func result(
        _ phase: AdventureScene.Phase,
        retry: @escaping () -> Void
    ) -> some View {
        VStack(spacing: 12) {
            Text(
                phase == .finished
                    ? "Abenteuer abgeschlossen" : "Mika wurde besiegt"
            )
            .font(.title2.bold())
            Button(phase == .finished ? "Neues Abenteuer" : "Level wiederholen")
            { retry() }
            .buttonStyle(.borderedProminent)
        }
        .multilineTextAlignment(.center)
        .padding(18)
        .background(.regularMaterial, in: .rect(cornerRadius: 16))
        .padding(8)
    }

    private func load() {
        do {
            let data = try AdventureData.load()
            var textures:
                [AdventureData.Form.Artwork: [MikaHeading: AdventureScene
                    .Poses]] = [:]
            for form in [
                data.campaign.player.human, data.campaign.player.ghost,
            ] {
                let isGhost = form.artwork == .mikaGhost
                var directions: [MikaHeading: AdventureScene.Poses] = [:]
                for heading in MikaHeading.allCases {
                    let idle = try renderMika(
                        isGhost: isGhost,
                        heading: heading
                    )
                    let walk = try (0..<MikaArtwork.walkFrameCount).map {
                        frame in
                        try renderMika(
                            isGhost: isGhost,
                            heading: heading,
                            walkFrame: frame
                        )
                    }
                    let attack = try (0..<2).map { frame in
                        try renderMika(
                            isGhost: isGhost,
                            heading: heading,
                            strike: frame
                        )
                    }
                    directions[heading] = AdventureScene.Poses(
                        idle: idle,
                        walk: walk,
                        attack: attack
                    )
                }
                textures[form.artwork] = directions
            }
            let game = AdventureScene(
                data: data,
                textures: textures,
                reducedMotion: reduceMotion,
                startingLevel: startingLevel,
                skinTint: skin.tint
            )
            game.onStatus = { status = $0 }
            playerName = data.campaign.player.name
            status = game.status
            scene = game
            loadError = nil
        } catch {
            loadError = error.localizedDescription
        }
    }

    private func renderMika(
        isGhost: Bool,
        heading: MikaHeading,
        walkFrame: Int? = nil,
        strike: Int? = nil
    ) throws -> SKTexture {
        let renderer = ImageRenderer(
            content: MikaSpriteArtwork(
                isGhost: isGhost,
                heading: heading,
                walkFrame: walkFrame,
                strike: strike
            )
        )
        renderer.scale = 0.65
        guard let image = renderer.cgImage else {
            throw ArtworkError.renderFailed
        }
        return SKTexture(cgImage: image)
    }

    private enum ArtworkError: LocalizedError {
        case renderFailed

        var errorDescription: String? {
            "Die Spielfigur konnte nicht geladen werden."
        }
    }
}

private struct AdventureHUD: View {
    let status: AdventureScene.Status
    let playerName: String

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline) {
                Text(status.level)
                    .font(.headline)
                Spacer()
                Text("Level \(status.levelNumber)/\(status.levelCount)")
                    .font(.subheadline.monospacedDigit())
            }
            HStack {
                Label(
                    "\(playerName) \(status.health)/\(status.maxHealth)",
                    systemImage: "heart.fill"
                )
                Spacer()
                if status.enemies == 0 {
                    Label(
                        "Portal offen",
                        systemImage: "circle.hexagongrid.fill"
                    )
                } else {
                    Text("Geister: \(status.enemies)")
                }
            }
            .font(.subheadline)

            if let boss = status.boss {
                VStack(alignment: .leading, spacing: 4) {
                    Text(boss.name)
                        .font(.caption.weight(.semibold))
                    ProgressView(
                        value: Double(boss.health),
                        total: Double(boss.maxHealth)
                    )
                    .tint(.orange)
                    .accessibilityLabel("Boss-Leben")
                }
                .padding(.top, 4)
            }
        }
    }
}

private struct AdventureControls: View {
    let scene: AdventureScene
    let status: AdventureScene.Status

    var body: some View {
        HStack(alignment: .bottom, spacing: 12) {
            AdventureJoystick { scene.movement = $0 }

            Spacer(minLength: 0)

            GhostMeter(
                percent: status.ghostPercent,
                isGhost: status.isGhost,
                transforming: status.transforming
            ) { scene.transform() }
            .frame(maxWidth: 220)
            .padding(.bottom, 17)

            Spacer(minLength: 0)

            VStack(spacing: 8) {
                if status.isGhost {
                    Button {
                        scene.toggleFlight()
                    } label: {
                        VStack(spacing: 2) {
                            Image(
                                systemName: status.isFlying
                                    ? "arrow.down.to.line" : "wind"
                            )
                            .font(.headline)
                            Text(status.isFlying ? "Landen" : "Fliegen")
                                .font(.caption2.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        .frame(width: 56, height: 56)
                        .background(
                            status.isFlying ? .teal : .black.opacity(0.82),
                            in: .circle
                        )
                        .overlay { Circle().strokeBorder(.white.opacity(0.42)) }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(status.isFlying ? "Landen" : "Fliegen")
                    .disabled(status.transforming)
                }

                Button {
                    scene.attack()
                } label: {
                    Image(systemName: "bolt.fill")
                        .font(.title2.bold())
                        .frame(width: 72, height: 72)
                        .background(
                            Color(red: 0.07, green: 0.39, blue: 0.29),
                            in: .circle
                        )
                        .overlay {
                            Circle().strokeBorder(
                                .white.opacity(0.36),
                                lineWidth: 2
                            )
                        }
                }
                .buttonStyle(.plain)
                .contentShape(.circle)
                .accessibilityLabel("Angriff")
                .disabled(status.transforming)
            }
            .padding(.bottom, 20)
        }
        .disabled(status.phase != .playing)
    }
}

private struct GhostMeter: View {
    let percent: Int
    let isGhost: Bool
    let transforming: Bool
    let transform: () -> Void

    private var ready: Bool { percent == 100 && !isGhost && !transforming }

    var body: some View {
        Group {
            if ready {
                Button(action: transform) { gauge }
                    .buttonStyle(.plain)
            } else {
                gauge
                    .accessibilityElement(children: .ignore)
            }
        }
        .accessibilityLabel(
            isGhost ? "Verbleibende Geisterkraft" : "Geisterkraft"
        )
        .accessibilityValue("\(percent) Prozent")
        .accessibilityHint(ready ? "Tippen zum Verwandeln" : "")
    }

    private var gauge: some View {
        VStack(spacing: 5) {
            Text(
                isGhost ? "Geisterform" : ready ? "Verwandeln" : "Geisterkraft"
            )
            .font(.caption.weight(.bold))
            ProgressView(value: Double(percent), total: 100)
                .tint(ready || isGhost ? .mint : .white)
            Text("\(percent) %")
                .font(.caption2.monospacedDigit())
        }
        .frame(maxWidth: .infinity, minHeight: 44)
        .padding(8)
        .background(.black.opacity(0.7), in: .rect(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(
                    ready ? .mint : .white.opacity(0.25),
                    lineWidth: ready ? 2 : 1
                )
        }
    }
}

private struct AdventureJoystick: View {
    let onMove: (CGVector) -> Void

    @GestureState private var dragging = false
    @State private var displacement = CGSize.zero

    private let radius: CGFloat = 38

    var body: some View {
        ZStack {
            Circle()
                .fill(.black.opacity(0.62))
                .overlay {
                    Circle().strokeBorder(.white.opacity(0.36), lineWidth: 2)
                }

            Image(systemName: "arrow.up.and.down.and.arrow.left.and.right")
                .font(.caption.weight(.bold))
                .frame(width: 38, height: 38)
                .background(.white.opacity(0.19), in: .circle)
                .offset(displacement)
        }
        .frame(width: 112, height: 112)
        .contentShape(.circle)
        .gesture(
            DragGesture(minimumDistance: 0)
                .updating($dragging) { _, active, _ in active = true }
                .onChanged { gesture in
                    let x = gesture.location.x - 56
                    let y = gesture.location.y - 56
                    let scale = radius / max(radius, hypot(x, y))
                    displacement = CGSize(width: x * scale, height: y * scale)
                    onMove(
                        CGVector(
                            dx: displacement.width / radius,
                            dy: -displacement.height / radius
                        )
                    )
                }
        )
        .onChange(of: dragging) { _, active in
            if !active {
                displacement = .zero
                onMove(.zero)
            }
        }
        .accessibilityLabel("Joystick zum Bewegen")
    }
}

private struct MikaSpriteArtwork: View {
    let isGhost: Bool
    let heading: MikaHeading
    let walkFrame: Int?
    let strike: Int?

    var body: some View {
        Canvas { context, _ in
            var context = context
            context.translateBy(x: -56, y: -84)
            MikaArtwork(
                isGhost: isGhost,
                time: 0,
                walkFrame: walkFrame,
                heading: heading,
                strike: strike
            ).draw(in: context)
        }
        .frame(width: 288, height: 370)
    }
}

#Preview {
    AdventureView(onExit: {})
}
