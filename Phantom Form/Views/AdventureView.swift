//
//  AdventureView.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import SpriteKit
import SwiftUI

struct AdventureView: View {
    let onExit: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var scene: AdventureScene?
    @State private var status: AdventureScene.Status?
    @State private var playerName = ""
    @State private var loadError: String?
    @State private var showLab = false

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Button("Start", systemImage: "chevron.left") { onExit() }
                Spacer()
                Button("Labor", systemImage: "flask") { showLab = true }
            }
            .buttonStyle(.bordered)

            if let scene, let status {
                AdventureHUD(status: status, playerName: playerName)
                GeometryReader { geometry in
                    let landscape =
                        geometry.size.width > geometry.size.height * 1.3
                    let layout =
                        landscape
                        ? AnyLayout(HStackLayout(spacing: 16))
                        : AnyLayout(VStackLayout(spacing: 8))
                    layout {
                        SpriteView(
                            scene: scene,
                            isPaused: showLab || scenePhase != .active
                        )
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(.black)
                        .clipShape(.rect(cornerRadius: 12))
                        .overlay {
                            if status.phase != .playing {
                                result(status.phase, retry: scene.retry)
                            }
                        }

                        AdventureControls(scene: scene, status: status)
                            .frame(maxWidth: landscape ? 250 : 440)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            } else if let loadError {
                Spacer()
                Text(loadError)
                    .multilineTextAlignment(.center)
                Button("Erneut laden") { load() }
                    .buttonStyle(.borderedProminent)
                Spacer()
            } else {
                ProgressView()
                    .frame(maxHeight: .infinity)
            }
        }
        .padding(12)
        .foregroundStyle(.white)
        .tint(Color(red: 0.53, green: 1, blue: 0.77))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            Color(red: 0.035, green: 0.055, blue: 0.09).ignoresSafeArea()
        )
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
            var textures: [AdventureData.Form.Artwork: SKTexture] = [:]
            for form in [
                data.campaign.player.human, data.campaign.player.ghost,
            ] {
                let renderer = ImageRenderer(
                    content: MikaSpriteArtwork(
                        isGhost: form.artwork == .mikaGhost
                    )
                )
                guard let image = renderer.cgImage else {
                    throw ArtworkError.renderFailed
                }
                textures[form.artwork] = SKTexture(cgImage: image)
            }
            let game = AdventureScene(
                data: data,
                textures: textures,
                reducedMotion: reduceMotion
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
        }
    }
}

private struct AdventureControls: View {
    let scene: AdventureScene
    let status: AdventureScene.Status

    var body: some View {
        HStack(spacing: 12) {
            AdventureJoystick { scene.movement = $0 }
            Spacer(minLength: 0)
            VStack(spacing: 6) {
                Button("Angriff", systemImage: "bolt.fill") { scene.attack() }
                    .buttonStyle(.borderedProminent)
                    .tint(Color(red: 0.07, green: 0.39, blue: 0.29))
                    .disabled(status.transforming)
                Button(
                    status.isGhost ? "Mensch" : "Geisterform",
                    systemImage: "sparkles"
                ) { scene.transform() }
                .buttonStyle(.bordered)
                .disabled(status.transforming)
            }
            .controlSize(.large)
        }
        .disabled(status.phase != .playing)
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
                .fill(.white.opacity(0.08))
                .overlay { Circle().strokeBorder(.white.opacity(0.25)) }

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

    var body: some View {
        Canvas { context, _ in
            var context = context
            context.translateBy(x: -56, y: -84)
            MikaArtwork(isGhost: isGhost, time: 0).draw(in: context)
        }
        .frame(width: 288, height: 370)
    }
}

#Preview {
    AdventureView(onExit: {})
}
