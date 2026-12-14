//
//  AdventureView.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import SpriteKit
import SwiftUI

struct AdventureView: View {
    var mode: GameMode = .story

    var startingLevel = 0
    var preparedAdventure: AdventureData? = nil
    var rerollDungeonOnRestart = true
    var fighterID = "mika"
    var skinID = "classic"

    var progress = FighterProgress()
    var onProgress: (AdventureScene.ProgressEvent) -> Void = { _ in }

    var onTutorialFinished: () -> Void = {}
    let onExit: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var scene: AdventureScene?
    @State private var status: AdventureScene.Status?
    @State private var playerName = ""
    @State private var storyMikaHair: HairAppearance = .standard
    @State private var loadError: String?
    @State private var dungeonPreviewConsumed = false
    @State private var showSkipConfirmation = false

    var body: some View {
        ZStack {
            Color(red: 0.035, green: 0.055, blue: 0.09)
                .ignoresSafeArea()

            if let scene, let status {
                SpriteView(
                    scene: scene,
                    isPaused: scenePhase != .active || showSkipConfirmation
                )
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .accessibilityHidden(true)

                VStack(spacing: 10) {
                    HStack {
                        PhantomBackButton {
                            onExit()
                        }

                        Spacer()
                        if mode == .tutorial {
                            Button("Skip") {
                                showSkipConfirmation = true
                            }
                        }
                    }
                    .buttonStyle(.bordered)
                    .tint(.white)

                    if let lesson = status.tutorialLesson {
                        TutorialHUD(
                            setting: status.level,
                            lesson: lesson,
                            dialogueIndex: status.tutorialDialogueIndex,
                            dialoguePending: status.tutorialDialoguePending
                        ) { scene.continueTutorialDialogue() }
                    } else {
                        AdventureHUD(status: status, playerName: playerName)
                            .padding(12)
                            .background(
                                .black.opacity(0.65),
                                in: .rect(cornerRadius: 16)
                            )
                    }

                    Spacer(minLength: 0)

                    AdventureControls(scene: scene, status: status)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .frame(maxWidth: 700)
                .disabled(status.storyDialoguePending)
                .accessibilityHidden(status.storyDialoguePending)

                if let dialogue = status.storyDialogue,
                    status.storyDialoguePending
                {
                    Color.ghostSurface.opacity(0.76)
                        .ignoresSafeArea()

                    StoryDialogueView(
                        line: dialogue,
                        character: status.storySpeaker,
                        mikaHair: storyMikaHair,
                        position: status.storyDialogueIndex + 1,
                        count: status.storyDialogueCount
                    ) {
                        scene.continueStoryDialogue()
                    }
                    .id(status.storyDialogueIndex)
                    .padding(16)
                    .frame(
                        maxWidth: .infinity,
                        maxHeight: .infinity,
                        alignment: .bottom
                    )
                }

                if status.phase != .playing {
                    result(status.phase, retry: { scene.retry() })
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(.black.opacity(0.45))
                }
            } else if let loadError {
                VStack(spacing: 12) {
                    Text(loadError)
                        .multilineTextAlignment(.center)

                    Button("Reload") {
                        load()
                    }
                    .buttonStyle(.borderedProminent)

                    if mode == .tutorial {
                        Button("Skip Prologue") {
                            showSkipConfirmation = true
                        }
                    }

                    Button("Back to Start") {
                        onExit()
                    }
                }
                .padding()
            } else {
                ProgressView()
            }
        }
        .foregroundStyle(.white)
        .tint(Color(red: 0.53, green: 1, blue: 0.77))
        .preferredColorScheme(.dark)
        .alert(
            "Skip Tutorial?",
            isPresented: $showSkipConfirmation
        ) {
            Button("Cancel", role: .cancel) {}

            Button("Skip", role: .destructive) {
                onTutorialFinished()
            }
        } message: {
            Text(
                "You will miss the introduction and gameplay instructions. You can replay the prologue from the main menu."
            )
        }
        .onChange(of: showSkipConfirmation) { _, presented in
            if presented {
                scene?.movement = .zero
            }
        }
        .task {
            if let scene {
                scene.onStatus = { status = $0 }
                scene.onProgress = onProgress
                status = scene.status
            } else {
                load()
            }
        }
        .onDisappear {
            scene?.onStatus = nil
            scene?.onProgress = nil
            scene?.movement = .zero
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
            if phase == .finished, mode == .tutorial {
                Text("TUTORIAL COMPLETE")
                    .font(.title2.bold())

                Text("CHAPTER I — AWAKENING")
                    .font(.headline)

                Text("Two Worlds. One Power.")
                    .font(.subheadline)
            } else {
                Text(
                    phase == .finished
                        ? "Adventure Completed"
                        : "\(playerName) was defeated"
                )
                .font(.title2.bold())
            }

            Button(
                phase == .finished
                    ? (mode == .tutorial
                        ? "Continue"
                        : mode == .dungeon && !rerollDungeonOnRestart
                            ? "Replay Dungeon"
                            : "New Adventure")
                    : "Replay Level"
            ) {
                if phase == .finished && mode == .tutorial {
                    onTutorialFinished()
                } else if phase == .finished && mode == .dungeon {
                    scene?.onStatus = nil
                    scene?.onProgress = nil
                    scene?.movement = .zero

                    scene = nil
                    status = nil

                    load()
                } else {
                    retry()
                }
            }
            .buttonStyle(
                GhostButtonStyle(variant: .primary)
            )
        }
        .multilineTextAlignment(.center)
        .padding(18)
        .background(.regularMaterial, in: .rect(cornerRadius: 16))
        .padding(8)
    }

    private func load() {
        do {
            let data: AdventureData
            if let preparedAdventure,
                !rerollDungeonOnRestart || !dungeonPreviewConsumed
            {
                data = preparedAdventure
            } else {
                data = try AdventureData.load(mode: mode)
            }
            let chosen = data.campaign.fighters.first { $0.id == fighterID }
            let fighter = progress.applying(
                to: chosen?.player ?? data.campaign.player
            )
            let style =
                fighterID == "mika"
                ? data.campaign.skins.first { $0.id == skinID }?.style
                    ?? .classic
                : chosen?.style ?? .classic
            var textures:
                [AdventureData.Form.Artwork: [MikaHeading: AdventureScene
                    .Poses]] = [:]
            for form in [
                fighter.human, fighter.ghost,
            ] {
                let isGhost = form.artwork == .mikaGhost
                var directions: [MikaHeading: AdventureScene.Poses] = [:]
                for heading in MikaHeading.allCases {
                    let idle = try renderMika(
                        isGhost: isGhost,
                        heading: heading,
                        style: style,
                        hair: fighter.resolvedHair
                    )
                    let walk = try (0..<MikaArtwork.walkFrameCount).map {
                        frame in
                        try renderMika(
                            isGhost: isGhost,
                            heading: heading,
                            style: style,
                            hair: fighter.resolvedHair,
                            walkFrame: frame
                        )
                    }
                    let attack = try (0..<2).map { frame in
                        try renderMika(
                            isGhost: isGhost,
                            heading: heading,
                            style: style,
                            hair: fighter.resolvedHair,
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
            var bossTextures: [String: SKTexture] = [:]
            if mode == .story {
                let storyBosses = Set(
                    data.campaign.enemies.compactMap(\.storyCharacterID)
                )
                for character in data.campaign.storyCast
                where storyBosses.contains(character.id) {
                    let portrait = StorySpiritPortrait(
                        portrait: character.portrait,
                        accent: Color(hex: character.accent)
                    )
                    let renderer = ImageRenderer(
                        content: portrait.frame(width: 220, height: 150)
                    )
                    guard let image = renderer.cgImage else {
                        throw ArtworkError.renderFailed
                    }
                    bossTextures[character.id] = SKTexture(cgImage: image)
                }
            }

            let game = AdventureScene(
                mode: mode,
                data: data,
                textures: textures,
                reducedMotion: reduceMotion,
                startingLevel: startingLevel,
                fighter: fighter,
                bossTextures: bossTextures
            )
            game.onStatus = { status = $0 }
            game.onProgress = onProgress
            playerName = fighter.name
            storyMikaHair = data.campaign.player.resolvedHair
            status = game.status
            scene = game
            loadError = nil
            dungeonPreviewConsumed = mode == .dungeon && rerollDungeonOnRestart
        } catch {
            loadError = error.localizedDescription
        }
    }

    private func renderMika(
        isGhost: Bool,
        heading: MikaHeading,
        style: FighterStyle,
        hair: HairAppearance,
        walkFrame: Int? = nil,
        strike: Int? = nil
    ) throws -> SKTexture {
        let renderer = ImageRenderer(
            content: MikaSpriteArtwork(
                isGhost: isGhost,
                heading: heading,
                walkFrame: walkFrame,
                strike: strike,
                style: style,
                hair: hair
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
            switch self {
            case .renderFailed:
                String(localized: "The character could not be loaded.")
            }
        }
    }
}

private struct TutorialHUD: View {
    let setting: String
    let lesson: TutorialData.Lesson
    let dialogueIndex: Int
    let dialoguePending: Bool
    let onContinue: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if lesson.step == .movement {
                Text(setting)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.ghostCyan)
            }

            HStack {
                Text(lesson.title)
                    .font(.headline)

                Spacer()

                Text(
                    "\(lesson.step.number)/\(TutorialData.Step.allCases.count)"
                )
                .font(.caption.monospacedDigit())
                .foregroundStyle(Color.ghostCyan)
            }

            if !lesson.dialogue.isEmpty {
                let line = lesson.dialogue[
                    min(dialogueIndex, lesson.dialogue.count - 1)
                ]

                Text("\(line.speaker): “\(line.text)”")
                    .font(.subheadline)
            }

            if dialoguePending {
                Button("Continue") {
                    onContinue()
                }
                .buttonStyle(.borderedProminent)
                .tint(.ghostMint)
            } else {
                Text(lesson.hint)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.ghostMint)
            }
        }
        .padding(12)
        .background(.black.opacity(0.78), in: .rect(cornerRadius: 14))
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

                if status.portalOpen {
                    Label(
                        "Portal Open",
                        systemImage: "circle.hexagongrid.fill"
                    )
                } else {
                    Text("Ghosts: \(status.enemies)")
                }
            }
            .font(.subheadline)

            if let boss = status.boss {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(boss.name)
                            .font(.caption.weight(.semibold))

                        if boss.phaseCount > 1 {
                            Spacer()

                            Text("Phase \(boss.phase)/\(boss.phaseCount)")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(Color.secondaryText)
                        }
                    }

                    ProgressView(
                        value: Double(boss.health),
                        total: Double(boss.maxHealth)
                    )
                    .tint(.orange)
                    .accessibilityLabel("Boss Health")
                }
                .padding(.top, 4)
            }
        }
    }
}

private struct AdventureControls: View {

    let scene: AdventureScene
    let status: AdventureScene.Status

    @Environment(\.verticalSizeClass)
    private var verticalSizeClass

    private var tutorialStep: TutorialData.Step? { status.tutorialLesson?.step }

    private var attackAvailable: Bool {
        guard let tutorialStep else { return true }
        return [.combat, .energy, .ghostAttack].contains(tutorialStep)
    }

    private var accent: Color {
        status.isGhost ? .phantomForm : .ghostMint
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 12) {

            AdventureJoystick(accent: accent) {
                scene.movement = $0
            }

            Spacer(minLength: 0)

            if tutorialStep?.hasReached(.energy) ?? true {
                GhostMeter(
                    percent: status.ghostPercent,
                    isGhost: status.isGhost,
                    transforming: status.transforming
                ) { scene.transform() }
                .frame(maxWidth: 220)
                .padding(.bottom, 17)
            }

            Spacer(minLength: 0)

            actionButtons
        }
        .disabled(
            status.phase != .playing || status.tutorialDialoguePending
                || status.storyDialoguePending
        )
    }

    // MARK: - Action Buttons

    private var actionButtons: some View {
        VStack(spacing: 8) {
            if status.isGhost {
                ghostAbilities
            }

            if tutorialStep?.hasReached(.combat) ?? true {
                GameplayButton(
                    icon: "attack",
                    label: "Attack",
                    accent: accent,
                    size: 72
                ) {
                    scene.attack()
                }
                .disabled(status.transforming || !attackAvailable)
            }
        }
        .padding(.bottom, 20)
    }

    // MARK: - Ghost Abilities

    private var ghostAbilities: some View {
        let layout =
            verticalSizeClass == .compact
            ? AnyLayout(HStackLayout(spacing: 8))
            : AnyLayout(VStackLayout(spacing: 8))

        return layout {
            if tutorialStep?.hasReached(.invisibility) ?? true {
                GameplayButton(
                    icon: status.isInvisible ? "visible" : "invisible",
                    label: status.isInvisible
                        ? "Become Visible"
                        : "Become Invisible",
                    accent: .ghostViolet,
                    size: 52,
                    active: status.isInvisible
                ) {
                    scene.toggleInvisibility()
                }
            }

            GameplayButton(
                icon: status.isFlying ? "land" : "flight",
                label: status.isFlying ? "Land" : "Fly",
                accent: .ghostCyan,
                size: 52,
                active: status.isFlying
            ) {
                scene.toggleFlight()
            }
        }
        .disabled(status.transforming)
    }
}

private struct GhostMeter: View {

    let percent: Int
    let isGhost: Bool
    let transforming: Bool
    let transform: () -> Void

    private var ready: Bool {
        percent == 100 && !isGhost && !transforming
    }

    private var accent: Color {
        if transforming {
            return .transformation
        }

        if isGhost && percent <= 15 {
            return .healthColor
        }

        if ready || isGhost {
            return .ghostCyan
        }

        return .ghostWhite
    }

    var body: some View {
        Group {
            if ready {
                Button(action: transform) {
                    gauge
                }
                .buttonStyle(.plain)
            } else {
                gauge
                    .accessibilityElement(children: .ignore)
            }
        }
        .accessibilityLabel(
            isGhost
                ? "Remaining Ghost Energy"
                : "Ghost Energy"
        )
        .accessibilityValue("\(percent) Percent")
        .accessibilityHint(
            ready ? "Tap to Transform" : ""
        )
    }

    private var gauge: some View {
        VStack(spacing: 6) {
            Text(
                transforming
                    ? "Transformation"
                    : isGhost
                        ? "Ghost Form"
                        : ready
                            ? "Transform"
                            : "Ghost Energy"
            )
            .font(.caption.weight(.bold))
            .foregroundStyle(accent)

            GeometryReader { geometry in
                let progress =
                    CGFloat(
                        min(max(percent, 0), 100)
                    ) / 100

                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.ghostBorder)

                    Capsule()
                        .fill(accent)
                        .frame(
                            width: geometry.size.width * progress
                        )
                }
            }
            .frame(height: 5)

            Text(Double(percent) / 100, format: .percent)
                .font(.caption2.monospacedDigit())
                .foregroundStyle(Color.titleColor)
        }
        .frame(maxWidth: .infinity, minHeight: 44)
        .padding(10)
        .background(
            Color.ghostSurface.opacity(0.92),
            in: .rect(cornerRadius: 12)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(
                    ready || isGhost
                        ? accent
                        : Color.ghostBorder,
                    lineWidth: ready ? 2 : 1
                )
        }
    }
}

private struct AdventureJoystick: View {

    var accent: Color = .ghostMint

    let onMove: (CGVector) -> Void

    @GestureState private var dragging = false
    @State private var displacement = CGSize.zero

    private let size: CGFloat = 112
    private let radius: CGFloat = 34
    private let deadzone: CGFloat = 0.15

    var body: some View {
        ZStack {
            base
            directionMarkers
            thumb
        }
        .frame(width: size, height: size)
        .contentShape(.circle)
        .gesture(
            DragGesture(minimumDistance: 0)
                .updating($dragging) { _, active, _ in
                    active = true
                }
                .onChanged { gesture in
                    updateMovement(at: gesture.location)
                }
                .onEnded { _ in
                    reset()
                }
        )
        .onChange(of: dragging) { _, active in
            if !active {
                reset()
            }
        }
        .onDisappear {
            reset()
        }
        .accessibilityLabel("Joystick to Move")
    }

    // MARK: - Base

    private var base: some View {
        ZStack {
            Circle()
                .fill(Color.ghostSurface.opacity(0.92))

            Circle()
                .strokeBorder(
                    dragging ? accent.opacity(0.6) : Color.ghostBorder,
                    lineWidth: 1.5
                )

            Circle()
                .strokeBorder(
                    Color.ghostBorder,
                    style: StrokeStyle(
                        lineWidth: 1,
                        dash: [3, 5]
                    )
                )
                .padding(18)
        }
    }

    // MARK: - Direction Markers

    private var directionMarkers: some View {
        ForEach(0..<4) { index in
            Capsule()
                .fill(Color.secondaryText)
                .frame(width: 8, height: 3)
                .offset(y: -47)
                .rotationEffect(
                    .degrees(Double(index) * 90)
                )
        }
    }

    // MARK: - Thumb

    private var thumb: some View {
        ZStack {
            Circle()
                .fill(Color.ghostSurfaceElevated)

            Circle()
                .strokeBorder(
                    accent.opacity(dragging ? 1 : 0.65),
                    lineWidth: 2
                )

            PhantomIcon(
                name: "joystick",
                size: 22,
                lineWidth: 2
            )
            .foregroundStyle(accent)
        }
        .frame(width: 40, height: 40)
        .offset(displacement)
    }

    // MARK: - Movement

    private func updateMovement(at location: CGPoint) {
        let x = location.x - size / 2
        let y = location.y - size / 2

        let distance = hypot(x, y)

        guard distance > 0 else {
            reset()
            return
        }

        let clampedDistance = min(distance, radius)

        let directionX = x / distance
        let directionY = y / distance

        displacement = CGSize(
            width: directionX * clampedDistance,
            height: directionY * clampedDistance
        )

        let normalized = clampedDistance / radius

        guard normalized > deadzone else {
            onMove(.zero)
            return
        }

        let strength =
            (normalized - deadzone) / (1 - deadzone)

        onMove(
            CGVector(
                dx: directionX * strength,
                dy: -directionY * strength
            )
        )
    }

    private func reset() {
        displacement = .zero
        onMove(.zero)
    }
}

struct MikaSpriteArtwork: View {
    let isGhost: Bool
    let heading: MikaHeading
    let walkFrame: Int?
    let strike: Int?
    var style: FighterStyle = .classic
    var hair: HairAppearance = .standard

    var body: some View {
        Canvas { context, _ in
            var context = context
            context.translateBy(x: -56, y: -54)
            context.scaleBy(x: 1, y: 0.94)
            MikaArtwork(
                isGhost: isGhost,
                time: 0,
                walkFrame: walkFrame,
                heading: heading,
                strike: strike,
                style: style,
                hair: hair
            ).draw(in: context)
        }
        .frame(width: 288, height: 370)
    }
}

#Preview {
    AdventureView(onExit: {})
}
