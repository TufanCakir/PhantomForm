//
//  AdventureScene.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import SpriteKit

enum MikaHeading: CaseIterable {
    case front, back, side
}

@MainActor
final class AdventureScene: SKScene {
    enum Phase: Equatable {
        case playing, defeated, finished
    }

    struct BossStatus: Equatable {
        let name: String
        let health: Int
        let maxHealth: Int
        let phase: Int
        let phaseCount: Int
    }

    struct Status: Equatable {
        let level: String
        let levelNumber: Int
        let levelCount: Int
        let health: Int
        let maxHealth: Int
        let enemies: Int
        let isGhost: Bool
        let transforming: Bool
        let phase: Phase
        let ghostPercent: Int
        let isFlying: Bool
        let isInvisible: Bool
        let tutorialLesson: TutorialData.Lesson?
        let tutorialDialogueIndex: Int
        let tutorialDialoguePending: Bool
        let boss: BossStatus?
        let portalOpen: Bool
        let storyDialogue: StoryData.Dialogue?
        let storySpeaker: AdventureData.StoryCharacter?
        let storyDialoguePending: Bool
        let storyDialogueIndex: Int
        let storyDialogueCount: Int
    }

    private struct Cell: Hashable {
        let column: Int
        let row: Int

        var center: CGPoint {
            CGPoint(x: CGFloat(column) * 30 + 15, y: CGFloat(row) * 30 + 15)
        }

        var neighbors: [Cell] {
            [
                Cell(column: column + 1, row: row),
                Cell(column: column - 1, row: row),
                Cell(column: column, row: row + 1),
                Cell(column: column, row: row - 1),
            ]
        }

        init(column: Int, row: Int) {
            self.column = column
            self.row = row
        }

        init(_ point: CGPoint) {
            self.init(
                column: Int(floor(point.x / 30)),
                row: Int(floor(point.y / 30))
            )
        }
    }

    // Ground coordinates drive the simulation; only the node's rendered position is projected.
    private final class GroundNode: SKNode {
        var groundPosition = CGPoint.zero {
            didSet {
                position = AdventureScene.project(groundPosition)
                zPosition = AdventureScene.depth(at: groundPosition)
            }
        }
    }

    private struct Opponent {
        let spec: AdventureData.Enemy
        let node: GroundNode
        var health: Int
        var engaged = false
        var attackTime: TimeInterval = 0
        var attackIndex = 0
        var pendingAttack: BossWindup?
    }

    private struct BossWindup {
        let attack: BossProfile.Attack
        let hazards: [BossHazard]
        let marker: SKNode
        let landing: CGPoint?
    }

    var movement = CGVector.zero
    var onStatus: ((Status) -> Void)?
    enum ProgressEvent {
        case defeatedEnemy(isBoss: Bool)
        case leftLevel(number: Int)
    }

    var onProgress: ((ProgressEvent) -> Void)?

    private let data: AdventureData
    private let mode: GameMode
    struct Poses {
        let idle: SKTexture
        let walk: [SKTexture]
        let attack: [SKTexture]
    }

    private let textures: [AdventureData.Form.Artwork: [MikaHeading: Poses]]
    private let bossTextures: [String: SKTexture]
    private var walkDistance: CGFloat = 0
    private var attackAnimation: TimeInterval = 0
    private var heading = MikaHeading.front
    private var facesLeft = false
    private let reducedMotion: Bool
    private let effects: CombatEffects
    private let ghostShader = CombatEffects.ghostShader()
    private var flightTrail: SKEmitterNode?
    private var wasInsideWall = false
    private let world = SKNode()
    private let followCamera = SKCameraNode()
    private let player = GroundNode()
    private let artwork = SKSpriteNode()
    private let fighter: AdventureData.Player
    private let portalAnchor = GroundNode()
    private let portal = SKShapeNode(ellipseOf: CGSize(width: 24, height: 36))
    private var walkable = Set<Cell>()
    private var phaseable = Set<Cell>()
    private var lastSafeGround = CGPoint.zero
    private var isFlying = false
    private var isInvisible = false
    private let invisibilityShader: SKShader
    private var lift: CGFloat = 0
    private var enemies: [Opponent] = []
    private var distance: [Cell: Int] = [:]
    private var routedFrom: Cell?
    private var levelIndex = 0
    private var health: Int
    private var isGhost = false
    private var ghostCharge = 0
    private var tutorialStep = TutorialData.Step.movement
    private var tutorialDialogueIndex = 0
    private var tutorialMarker: SKNode?
    private var tutorialPassedGuard = false
    private var tutorialEnteredWall = false

    private var storyDialogues: [StoryData.Dialogue] = []
    private var storyDialogueIndex = 0

    private var bossIntroPlayed = false
    private var bossOutroPlayed = false

    private var currentChapter: StoryData.Chapter? {
        guard mode == .story, data.tutorial == nil else {
            return nil
        }

        return data.story?.chapter(for: levelIndex + 1)
    }

    private var storyDialoguePending: Bool {
        storyDialogueIndex < storyDialogues.count
    }

    private var currentStoryDialogue: StoryData.Dialogue? {
        guard
            storyDialogues.indices.contains(
                storyDialogueIndex
            )
        else {
            return nil
        }

        return storyDialogues[storyDialogueIndex]
    }

    private var portalOpen: Bool {
        enemies.isEmpty && !storyDialoguePending
            && (data.tutorial == nil || tutorialStep == .portal)
            && (currentChapter == nil || (bossIntroPlayed && bossOutroPlayed))
    }

    private var tutorialLesson: TutorialData.Lesson? {
        data.tutorial?.lessons.first { $0.step == tutorialStep }
    }

    private var tutorialDialoguePending: Bool {
        guard let lesson = tutorialLesson, lesson.dialogue.count > 1 else {
            return false
        }
        return tutorialDialogueIndex < lesson.dialogue.count
    }
    private var ghostTime: TimeInterval = 0
    private var lastStatus: Status?
    private var transforming = false
    private var phase = Phase.playing
    private var previousTime: TimeInterval?
    private var attackCooldown: TimeInterval = 0
    private var invulnerability: TimeInterval = 0
    private var facing = CGVector(dx: 0, dy: 1)

    var status: Status {
        let boss = enemies.first { $0.engaged && $0.spec.bossName != nil }
            .flatMap { enemy in
                enemy.spec.bossName.map {
                    let profile = enemy.spec.bossProfile ?? .standard
                    let fraction =
                        Double(enemy.health) / Double(enemy.spec.health)
                    return BossStatus(
                        name: $0,
                        health: enemy.health,
                        maxHealth: enemy.spec.health,
                        phase: profile.phaseIndex(healthFraction: fraction) + 1,
                        phaseCount: profile.phases?.count ?? 1
                    )
                }
            }
        let percent =
            isGhost
            ? Int(ceil(100 * ghostTime / fighter.ghostDuration))
            : ghostCharge
        return Status(
            level: data.levels[levelIndex].name,
            levelNumber: levelIndex + 1,
            levelCount: data.levels.count,
            health: health,
            maxHealth: fighter.health,
            enemies: enemies.count,
            isGhost: isGhost,
            transforming: transforming,
            phase: phase,
            ghostPercent: percent,
            isFlying: isFlying,
            isInvisible: isInvisible,
            tutorialLesson: tutorialLesson,
            tutorialDialogueIndex: tutorialDialogueIndex,
            tutorialDialoguePending: tutorialDialoguePending,
            boss: boss,
            portalOpen: portalOpen,
            storyDialogue: currentStoryDialogue,
            storySpeaker: currentStoryDialogue.flatMap { line in
                data.campaign.storyCast.first { $0.id == line.speaker }
            },
            storyDialoguePending: storyDialoguePending,
            storyDialogueIndex: storyDialogueIndex,
            storyDialogueCount: storyDialogues.count,
        )
    }

    private var form: AdventureData.Form {
        isGhost ? fighter.ghost : fighter.human
    }

    init(
        mode: GameMode = .story,
        data: AdventureData,
        textures: [AdventureData.Form.Artwork: [MikaHeading: Poses]],
        reducedMotion: Bool,
        startingLevel: Int = 0,
        fighter: AdventureData.Player? = nil,
        bossTextures: [String: SKTexture] = [:]
    ) {
        self.data = data
        self.textures = textures
        self.bossTextures = bossTextures
        self.reducedMotion = reducedMotion
        effects = CombatEffects(reducedMotion: reducedMotion)
        invisibilityShader = CombatEffects.invisibilityShader(
            reducedMotion: reducedMotion
        )
        let fighter = fighter ?? data.campaign.player
        self.fighter = fighter
        levelIndex = min(max(0, startingLevel), data.levels.count - 1)
        health = fighter.health
        self.mode = mode
        super.init(size: CGSize(width: 360, height: 480))

        scaleMode = .resizeFill

        addChild(world)
        addChild(followCamera)

        camera = followCamera

        updateCameraScale()

        player.addChild(artwork)
        artwork.zPosition = 1
        portalAnchor.addChild(portal)
        portal.position.y = 14
        portal.zPosition = 1
        artwork.size = CGSize(width: 30, height: 45)
        artwork.position.y = 14
        backgroundColor = .black
        loadLevel()
    }

    required init?(coder: NSCoder) { nil }

    func retry() {
        isPaused = false
        world.isPaused = false

        movement = .zero
        health = fighter.health

        if phase == .finished {
            levelIndex = 0
        }

        isGhost = false
        transforming = false
        previousTime = nil
        lastStatus = nil

        loadLevel()
    }

    func transform() {
        guard phase == .playing, !transforming, !isGhost, ghostCharge == 100,
            !tutorialDialoguePending, !storyDialoguePending,
            data.tutorial == nil || tutorialStep == .transformation
        else { return }
        ghostCharge = 0
        changeForm(toGhost: true)
    }

    func toggleFlight() {
        guard phase == .playing, isGhost, !transforming,
            !tutorialDialoguePending, !storyDialoguePending,
            data.tutorial == nil || tutorialStep.hasReached(.flight)
        else { return }
        isFlying.toggle()
        if isFlying, data.tutorial != nil, tutorialStep == .flight {
            enterTutorialStep(.invisibility)
        }
        publish()
    }

    func toggleInvisibility() {
        guard phase == .playing, isGhost, !transforming,
            !tutorialDialoguePending, !storyDialoguePending,
            data.tutorial == nil || tutorialStep.hasReached(.invisibility)
        else { return }
        isInvisible.toggle()

        if isInvisible {
            // Lose the current target and cancel attacks that were still being aimed.
            for index in enemies.indices {
                enemies[index].engaged = false
                enemies[index].pendingAttack?.marker.removeFromParent()
                enemies[index].pendingAttack = nil
                enemies[index].attackTime = 0
            }
        }

        updateGhostAppearance()
        publish()
    }

    private func startStoryDialogue(
        _ dialogues: [StoryData.Dialogue]
    ) {
        guard !dialogues.isEmpty, !storyDialoguePending else { return }

        storyDialogues = dialogues
        storyDialogueIndex = 0
        movement = .zero
        // SKActions drive transformation and projectiles, independently of update(_:).
        world.isPaused = true
        updatePortal()
        publish()
    }

    func continueStoryDialogue() {
        guard storyDialoguePending else {
            return
        }

        storyDialogueIndex += 1

        if !storyDialoguePending {
            storyDialogues.removeAll()
            storyDialogueIndex = 0
            movement = .zero
            world.isPaused = false
            updatePortal()
        }

        publish()
    }

    private func changeForm(toGhost: Bool) {
        if !toGhost {
            isInvisible = false
            updateGhostAppearance()
            if !canStand(at: player.groundPosition, radius: 8) {
                player.groundPosition = lastSafeGround
            }
            isFlying = false
            lift = 0
            artwork.position.y = 14
        }
        guard !reducedMotion else {
            finishFormChange(toGhost: toGhost)
            publish()
            return
        }

        transforming = true
        attackAnimation = 0
        updatePose(distance: 0)
        let nextForm =
            toGhost ? fighter.ghost : fighter.human
        let reveal = SKCropNode()
        reveal.position = artwork.position
        reveal.zPosition = 1

        let nextArtwork = SKSpriteNode(
            texture: textures[nextForm.artwork]?[heading]?.idle,
            size: artwork.size
        )
        nextArtwork.xScale = artwork.xScale
        if toGhost { nextArtwork.shader = ghostShader }
        reveal.addChild(nextArtwork)
        let mask = SKSpriteNode(
            color: .white,
            size: CGSize(width: artwork.size.width, height: 48)
        )
        mask.yScale = 0.001
        reveal.maskNode = mask
        player.addChild(reveal)
        mask.run(.scaleY(to: 1, duration: 0.48))

        for direction in [-1.0, 1.0] {
            let ring = SKShapeNode(ellipseOf: CGSize(width: 38, height: 9))
            ring.position.y = 14
            ring.strokeColor = .white
            ring.glowWidth = 3
            ring.lineWidth = 2
            ring.zPosition = 3
            player.addChild(ring)
            ring.run(
                .sequence([
                    .moveBy(x: 0, y: direction * 24, duration: 0.48),
                    .fadeOut(withDuration: 0.12), .removeFromParent(),
                ])
            )
        }
        player.run(
            .sequence([
                .wait(forDuration: 0.48),
                .run { [weak self, weak reveal] in
                    guard let self else { return }
                    self.finishFormChange(toGhost: toGhost)
                    reveal?.removeFromParent()
                },
                .wait(forDuration: 0.12),
                .run { [weak self] in
                    self?.transforming = false
                    self?.publish()
                },
            ])
        )
        publish()
    }

    private func finishFormChange(toGhost: Bool) {
        isGhost = toGhost
        effects.burst(
            .transformation,
            at: Self.project(player.groundPosition, height: 15),
            in: world
        )
        ghostTime = toGhost ? fighter.ghostDuration : 0
        updateArtwork()
        if data.tutorial != nil {
            if toGhost, tutorialStep == .transformation {
                enterTutorialStep(.flight)
            } else if !toGhost, tutorialStep == .returnToHuman {
                enterTutorialStep(.portal)
            }
        }
    }

    private func finishBossEncounter(_ boss: AdventureData.Enemy) {
        guard !bossOutroPlayed, let chapter = currentChapter,
            boss.bossName != nil, boss.bossID == chapter.bossID
        else { return }
        bossOutroPlayed = true
        startStoryDialogue(chapter.afterBoss)
    }

    func attack() {
        guard phase == .playing, !transforming, attackCooldown <= 0,
            !tutorialDialoguePending, !storyDialoguePending,
            data.tutorial == nil
                || [.combat, .energy, .ghostAttack].contains(tutorialStep)
        else { return }

        let target = enemies.indices
            .filter { index in
                let point = enemies[index].node.groundPosition
                let range = separation(player.groundPosition, point)
                return range <= form.range && clearPath(to: point)
                    && (data.tutorial == nil || tutorialStep != .ghostAttack
                        || range > fighter.human.range)
            }
            .min {
                separation(
                    player.groundPosition,
                    enemies[$0].node.groundPosition
                )
                    < separation(
                        player.groundPosition,
                        enemies[$1].node.groundPosition
                    )
            }

        if let target, let chapter = currentChapter,
            enemies[target].spec.bossName != nil,
            enemies[target].spec.bossID == chapter.bossID,
            !bossIntroPlayed
        {
            checkBossEncounter()
            return
        }

        attackCooldown = form.cooldown
        let origin = Self.project(player.groundPosition, height: 15 + lift)
        let end: CGPoint
        if let target {
            let node = enemies[target].node
            let feet = player.position
            let targetFeet = Self.project(node.groundPosition)
            let dx = targetFeet.x - feet.x
            let dy = targetFeet.y - feet.y
            let angle = followCamera.zRotation
            look(
                x: dx * cos(angle) + dy * sin(angle),
                y: -dx * sin(angle) + dy * cos(angle)
            )
            end = Self.project(node.groundPosition, height: 10)
            enemies[target].health -= form.damage
            if !isInvisible { enemies[target].engaged = true }
            if enemies[target].health <= 0 {
                let defeated = enemies.remove(at: target)
                if data.tutorial != nil {
                    tutorialEnemyDefeated()
                } else {
                    if !isGhost {
                        ghostCharge = min(
                            100,
                            ghostCharge + defeated.spec.charge
                        )
                    }
                    onProgress?(
                        .defeatedEnemy(isBoss: defeated.spec.bossName != nil)
                    )
                }
                defeated.pendingAttack?.marker.removeFromParent()
                node.removeFromParent()
                finishBossEncounter(defeated.spec)
                updatePortal()
                if storyDialoguePending { return }
            } else {
                node.run(
                    .sequence([
                        .fadeAlpha(to: 0.35, duration: 0.07),
                        .fadeIn(withDuration: 0.09),
                    ])
                )
            }
        } else {
            end = CGPoint(
                x: origin.x + facing.dx * 22,
                y: origin.y + facing.dy * 22
            )
        }

        attackAnimation = 0.24
        updatePose(distance: 0)
        publish()
        let trace = CGMutablePath()
        trace.move(to: origin)
        trace.addQuadCurve(
            to: end,
            control: CGPoint(
                x: (origin.x + end.x) / 2,
                y: (origin.y + end.y) / 2 + 11
            )
        )
        let flash = SKShapeNode(path: trace)
        flash.strokeColor = isGhost ? .green : .white
        flash.glowWidth = 3
        flash.lineWidth = 3
        flash.zPosition = player.zPosition + 2
        world.addChild(flash)
        flash.run(
            .sequence([.fadeOut(withDuration: 0.17), .removeFromParent()])
        )

        if isGhost {
            launchGhostProjectile(
                from: origin,
                to: end,
                along: trace,
                hit: target != nil
            )
        }
    }

    private func launchGhostProjectile(
        from origin: CGPoint,
        to end: CGPoint,
        along path: CGPath,
        hit: Bool
    ) {
        let projectile = SKNode()
        projectile.position = origin
        projectile.zPosition = 3_120

        let core = SKShapeNode(circleOfRadius: 4)
        core.fillColor = .white
        core.strokeColor = .green
        core.glowWidth = 5
        projectile.addChild(core)

        let trail = effects.emitter(for: .shotTrail, target: world)
        if let trail { projectile.addChild(trail) }
        world.addChild(projectile)

        projectile.run(
            .sequence([
                .follow(
                    path,
                    asOffset: false,
                    orientToPath: false,
                    duration: 0.14
                ),
                .run { [weak self, weak trail, weak core] in
                    core?.removeFromParent()
                    trail?.particleBirthRate = 0
                    guard let self, hit else { return }
                    self.effects.burst(.impact, at: end, in: self.world)
                },
                .wait(
                    forDuration: (trail?.particleLifetime ?? 0)
                        + (trail?.particleLifetimeRange ?? 0)
                ),
                .removeFromParent(),
            ])
        )
    }

    override func update(_ currentTime: TimeInterval) {
        let elapsed =
            previousTime.map { min(0.05, max(0, currentTime - $0)) } ?? 0
        previousTime = currentTime
        guard phase == .playing,
            !tutorialDialoguePending,
            !storyDialoguePending
        else {
            return
        }

        defer { publish() }
        if isGhost, !transforming,
            data.tutorial == nil || tutorialStep == .returnToHuman
        {
            ghostTime = max(0, ghostTime - elapsed)
            if ghostTime == 0 { changeForm(toGhost: false) }
        }

        attackCooldown -= elapsed
        attackAnimation = max(0, attackAnimation - elapsed)
        invulnerability -= elapsed
        let previousPosition = player.groundPosition
        if movement != .zero, !transforming {
            let angle = followCamera.zRotation
            let screenX = movement.dx * cos(angle) - movement.dy * sin(angle)
            let screenY = movement.dx * sin(angle) + movement.dy * cos(angle)
            let groundDelta = CGVector(
                dx: screenX - Self.shear * screenY / Self.pitch,
                dy: screenY / Self.pitch
            )
            let length = hypot(groundDelta.dx, groundDelta.dy)
            let inputLength = hypot(movement.dx, movement.dy)
            if attackAnimation == 0 {
                facing = CGVector(
                    dx: screenX / inputLength,
                    dy: screenY / inputLength
                )
                look(x: movement.dx, y: movement.dy)
            }
            let strength = min(1, inputLength)
            let direction = CGVector(
                dx: groundDelta.dx / length,
                dy: groundDelta.dy / length
            )
            move(
                player,
                delta: direction,
                by: form.speed * elapsed * strength * (isFlying ? 1.28 : 1),
                radius: 8
            )
        }

        updatePose(
            distance: separation(previousPosition, player.groundPosition)
        )
        if canStand(at: player.groundPosition, radius: 8) {
            lastSafeGround = player.groundPosition
        }
        let targetLift: CGFloat =
            isFlying ? data.levels[levelIndex].wallHeight + 10 : 0
        lift +=
            (targetLift - lift) * (reducedMotion ? 1 : 1 - exp(-10 * elapsed))
        artwork.position.y = 14 + lift
        updateGhostEffects()
        if isGhost { player.zPosition = 3_100 }
        updateCamera()
        updateTutorialPosition(from: previousPosition)
        checkBossEncounter()

        guard !storyDialoguePending else {
            return
        }
        if !isInvisible,
            data.tutorial == nil
                || [.combat, .energy, .invisibility].contains(tutorialStep)
        {
            updateEnemies(elapsed: elapsed)
        }
        guard phase == .playing else { return }

        if portalOpen,
            separation(player.groundPosition, portalAnchor.groundPosition) < 14
        {
            if data.tutorial == nil {
                onProgress?(.leftLevel(number: levelIndex + 1))
            }
            if levelIndex + 1 == data.levels.count {
                stopFlightTrail()
                isInvisible = false
                updateGhostAppearance()
                phase = .finished
                movement = .zero
                publish()
            } else {
                levelIndex += 1
                health = fighter.health
                loadLevel()
            }
        }
    }

    func continueTutorialDialogue() {
        guard tutorialDialoguePending else { return }
        tutorialDialogueIndex += 1
        publish()
    }

    private func tutorialEnemyDefeated() {
        switch tutorialStep {
        case .combat where enemies.isEmpty:
            enterTutorialStep(.awakening)
        case .energy:
            let total = tutorialLesson?.spawns?.count ?? 1
            ghostCharge = 100 * (total - enemies.count) / total
            if ghostCharge == 100 { enterTutorialStep(.transformation) }
        case .ghostAttack where isGhost && enemies.isEmpty:
            enterTutorialStep(.returnToHuman)
        default:
            break
        }
    }

    private func enterTutorialStep(_ step: TutorialData.Step) {
        tutorialStep = step
        tutorialDialogueIndex = 0
        if tutorialDialoguePending { movement = .zero }

        tutorialMarker?.removeFromParent()
        tutorialMarker = nil
        guard let lesson = tutorialLesson else { return }
        if let target = lesson.target {
            let marker = SKShapeNode(ellipseOf: CGSize(width: 26, height: 17))
            marker.position = Self.project(
                tutorialPosition(column: target.column, row: target.row),
                height: 1
            )
            marker.fillColor = .cyan.withAlphaComponent(0.20)
            marker.strokeColor = .cyan
            marker.lineWidth = 2
            marker.glowWidth = 4
            marker.zPosition = 3_120
            if step == .awakening {
                let reactor = SKShapeNode(
                    ellipseOf: CGSize(width: 32, height: 48)
                )
                reactor.position.y = 25
                reactor.fillColor = .magenta.withAlphaComponent(0.20)
                reactor.strokeColor = .cyan
                reactor.lineWidth = 3
                reactor.glowWidth = 5
                marker.addChild(reactor)
            }
            world.addChild(marker)
            tutorialMarker = marker
        }
        for spawnPoint in lesson.spawns ?? [] {
            if let spec = data.campaign.enemies.first(where: {
                $0.tile == spawnPoint.tile
            }) {
                spawn(
                    spec,
                    at: tutorialPosition(
                        column: spawnPoint.column,
                        row: spawnPoint.row
                    )
                )
            }
        }
        updatePortal()
        publish()
    }

    private func tutorialPosition(column: Int, row: Int) -> CGPoint {
        Cell(column: column, row: data.levels[levelIndex].map.count - 1 - row)
            .center
    }

    private func updateTutorialPosition(from previous: CGPoint) {
        guard let lesson = tutorialLesson, let target = lesson.target else {
            return
        }
        let current = player.groundPosition
        if tutorialStep == .invisibility, isInvisible,
            let guardPosition = enemies.first?.node.groundPosition,
            previous.x < guardPosition.x, current.x >= guardPosition.x
        {
            tutorialPassedGuard = true
        }
        if tutorialStep == .wall, isGhost, wasInsideWall {
            tutorialEnteredWall = true
        }

        let marker = tutorialPosition(column: target.column, row: target.row)
        guard separation(current, marker) < 22 else { return }
        switch tutorialStep {
        case .movement:
            enterTutorialStep(.combat)
        case .awakening:
            let origin = Self.project(marker, height: 25)
            effects.burst(.transformation, at: origin, in: world)
            if !reducedMotion {
                let rupture = SKShapeNode(
                    ellipseOf: CGSize(width: 32, height: 48)
                )
                rupture.position = origin
                rupture.strokeColor = .cyan
                rupture.glowWidth = 7
                rupture.lineWidth = 3
                rupture.zPosition = 3_121
                world.addChild(rupture)
                rupture.run(
                    .sequence([
                        .group([
                            .scale(to: 2, duration: 0.35),
                            .fadeOut(withDuration: 0.35),
                        ]),
                        .removeFromParent(),
                    ])
                )
            }
            enterTutorialStep(.energy)
        case .invisibility where isInvisible && tutorialPassedGuard:
            for enemy in enemies { enemy.node.removeFromParent() }
            enemies.removeAll()
            enterTutorialStep(.wall)
        case .wall where tutorialEnteredWall && !wasInsideWall:
            enterTutorialStep(.ghostAttack)
        default:
            break
        }
    }

    private func updateEnemies(elapsed: TimeInterval) {
        let playerCell = Cell(player.groundPosition)
        if routedFrom != playerCell {
            routeEnemies(from: playerCell)
        }

        for index in enemies.indices {
            let steps =
                distance[Cell(enemies[index].node.groundPosition)] ?? Int.max
            let isBoss = enemies[index].spec.bossName != nil
            if isBoss, let chapter = currentChapter,
                enemies[index].spec.bossID == chapter.bossID, !bossIntroPlayed
            {
                continue
            }
            if steps <= (isBoss ? 4 : 5) { enemies[index].engaged = true }
            guard enemies[index].engaged else { continue }

            if isBoss {
                updateBoss(at: index, toward: playerCell, elapsed: elapsed)
            } else {
                let enemy = enemies[index]
                moveEnemy(enemy, toward: playerCell, elapsed: elapsed)
                if invulnerability <= 0,
                    separation(enemy.node.groundPosition, player.groundPosition)
                        < enemy.spec.radius + 8,
                    clearPath(to: enemy.node.groundPosition)
                {
                    takeDamage(enemy.spec.damage)
                }
            }

            if phase != .playing { return }
        }
    }

    private func updateGhostEffects() {
        let insideWall =
            isGhost && !walkable.contains(Cell(player.groundPosition))
        if isGhost, wasInsideWall, !insideWall {
            effects.burst(
                .wallBurst,
                at: Self.project(player.groundPosition, height: 12 + lift),
                in: world
            )
        }
        wasInsideWall = insideWall

        if isGhost, isFlying, !transforming {
            if flightTrail == nil,
                let trail = effects.emitter(for: .flightTrail, target: world)
            {
                trail.position = Self.project(
                    player.groundPosition,
                    height: lift + 6
                )
                world.addChild(trail)
                flightTrail = trail
            }
            flightTrail?.position = Self.project(
                player.groundPosition,
                height: lift + 6
            )
        } else {
            stopFlightTrail()
        }
    }

    private func stopFlightTrail() {
        guard let trail = flightTrail else { return }
        trail.particleBirthRate = 0
        trail.run(
            .sequence([
                .wait(
                    forDuration: trail.particleLifetime
                        + trail.particleLifetimeRange
                ),
                .removeFromParent(),
            ])
        )
        flightTrail = nil
    }

    private func checkBossEncounter() {

        guard !bossIntroPlayed,
            !storyDialoguePending,
            let chapter = currentChapter,
            let boss = enemies.first(where: {
                $0.spec.bossName != nil && $0.spec.bossID == chapter.bossID
            })
        else {
            return
        }

        let point = boss.node.groundPosition

        guard
            separation(
                player.groundPosition,
                point
            ) <= max(150, form.range),
            clearPath(to: point)
        else {
            return
        }

        bossIntroPlayed = true

        startStoryDialogue(chapter.beforeBoss)
    }

    private func loadLevel() {
        world.isPaused = false
        world.removeAllChildren()
        previousTime = nil
        tutorialMarker = nil
        tutorialPassedGuard = false
        tutorialEnteredWall = false
        flightTrail = nil
        wasInsideWall = false
        isInvisible = false
        player.removeAllActions()
        player.children.forEach { child in
            if child === artwork { return }
            child.removeFromParent()
        }
        player.addChild(shadow(width: 24))
        player.alpha = 1
        heading = .front
        facesLeft = false
        attackAnimation = 0
        walkable.removeAll()
        phaseable.removeAll()
        isFlying = false
        lift = 0
        artwork.position.y = 14
        enemies.removeAll()
        routedFrom = nil
        movement = .zero
        facing = CGVector(dx: 0, dy: 1)
        attackCooldown = 0
        invulnerability = 0
        transforming = false
        isGhost = false
        ghostTime = 0
        ghostCharge = 0
        followCamera.zRotation = 0
        phase = .playing

        let level = data.levels[levelIndex]
        let floor = color(level.floor)
        let wall = color(level.wall)

        let scaling = DifficultyScaling(
            level: levelIndex + 1
        )

        let enemyTypes = Dictionary(
            uniqueKeysWithValues: data.campaign.enemies.map { enemy in
                let spec =
                    mode == .dungeon
                    ? scaling.scale(enemy)
                    : enemy

                return (enemy.tile, spec)
            }
        )
        let rows = level.map.reversed().map(Array.init)
        for (row, tiles) in rows.enumerated() {
            for (column, tile) in tiles.enumerated() {
                let cell = Cell(column: column, row: row)
                if tile == "#" {
                    // Only the walls that border the playable route need visible geometry.
                    let bordersRoute = cell.neighbors.contains { neighbor in
                        rows.indices.contains(neighbor.row)
                            && rows[neighbor.row].indices.contains(
                                neighbor.column
                            )
                            && rows[neighbor.row][neighbor.column] != "#"
                    }
                    if bordersRoute {
                        drawWall(
                            at: cell,
                            color: wall,
                            height: level.wallHeight
                        )
                    }
                    continue
                }

                drawFloor(at: cell, color: floor)
                walkable.insert(cell)

                switch tile {
                case "P": player.groundPosition = cell.center
                case "O": portalAnchor.groundPosition = cell.center
                default:
                    if let spec = enemyTypes[String(tile)] {
                        spawn(spec, at: cell.center)
                    }
                }
            }
        }

        phaseable = walkable
        for space in walkable {
            for dx in -2...2 {
                for dy in -2...2 where abs(dx) + abs(dy) <= 2 {
                    let nearby = Cell(
                        column: space.column + dx,
                        row: space.row + dy
                    )
                    if nearby.row > 0, nearby.row < rows.count - 1,
                        nearby.column > 0, nearby.column < rows[0].count - 1
                    {
                        phaseable.insert(nearby)
                    }
                }
            }
        }
        storyDialogues.removeAll()
        storyDialogueIndex = 0

        bossIntroPlayed = false
        bossOutroPlayed = false

        lastSafeGround = player.groundPosition
        portal.lineWidth = 2
        world.addChild(portalAnchor)
        updatePortal()
        world.addChild(player)
        updateArtwork()
        updateCamera()
        if data.tutorial != nil { enterTutorialStep(.movement) }
        if let chapter = currentChapter { startStoryDialogue(chapter.intro) }
        publish()
    }

    private static let shear: CGFloat = 0.30
    private static let pitch: CGFloat = 0.66

    private static func project(_ point: CGPoint, height: CGFloat = 0)
        -> CGPoint
    {
        CGPoint(x: point.x + point.y * shear, y: point.y * pitch + height)
    }

    private static func depth(at point: CGPoint) -> CGFloat {
        3_000 - point.y
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        updateCameraScale()
    }

    private func updateCameraScale() {
        guard size.width > 0, size.height > 0 else {
            return
        }

        let isLandscape = size.width > size.height

        let visibleHeight: CGFloat = isLandscape ? 245 : 420

        followCamera.setScale(visibleHeight / size.height)
    }

    // MARK: - Camera

    private func updateCamera() {
        followCamera.zRotation = 0

        followCamera.position = Self.project(
            player.groundPosition,
            height: 28
        )
    }

    private func drawFloor(at cell: Cell, color: SKColor) {
        let inset: CGFloat = 14.6
        let center = cell.center
        let tile = face(
            [
                Self.project(CGPoint(x: center.x - inset, y: center.y - inset)),
                Self.project(CGPoint(x: center.x + inset, y: center.y - inset)),
                Self.project(CGPoint(x: center.x + inset, y: center.y + inset)),
                Self.project(CGPoint(x: center.x - inset, y: center.y + inset)),
            ],
            fill: color.withAlphaComponent(
                (cell.column + cell.row).isMultiple(of: 2) ? 1 : 0.87
            )
        )
        world.addChild(tile)
    }

    private func drawWall(at cell: Cell, color: SKColor, height: CGFloat) {
        let center = cell.center
        let a = Self.project(CGPoint(x: center.x - 15, y: center.y - 15))
        let b = Self.project(CGPoint(x: center.x + 15, y: center.y - 15))
        let c = Self.project(CGPoint(x: center.x + 15, y: center.y + 15))
        let d = Self.project(CGPoint(x: center.x - 15, y: center.y + 15))
        let top = [a, b, c, d].map { CGPoint(x: $0.x, y: $0.y + height) }

        let block = SKNode()
        block.zPosition = Self.depth(at: CGPoint(x: a.x, y: center.y - 15))
        block.addChild(
            face([a, b, top[1], top[0]], fill: color.withAlphaComponent(0.82))
        )
        block.addChild(
            face([a, d, top[3], top[0]], fill: color.withAlphaComponent(0.56))
        )
        let cap = face(top, fill: color)
        cap.strokeColor = .white.withAlphaComponent(0.16)
        cap.lineWidth = 0.7
        block.addChild(cap)
        world.addChild(block)
    }

    private func face(_ vertices: [CGPoint], fill: SKColor) -> SKShapeNode {
        let path = CGMutablePath()
        path.addLines(between: vertices)
        path.closeSubpath()
        let node = SKShapeNode(path: path)
        node.fillColor = fill
        node.strokeColor = .clear
        return node
    }

    private func shadow(width: CGFloat) -> SKShapeNode {
        let shadow = SKShapeNode(ellipseOf: CGSize(width: width, height: 7))
        shadow.fillColor = .black.withAlphaComponent(0.65)
        shadow.strokeColor = .clear
        return shadow
    }

    private func spawn(_ spec: AdventureData.Enemy, at point: CGPoint) {
        let radius = spec.radius
        if let texture = storyBossTexture(for: spec) {
            let node = GroundNode()
            node.groundPosition = point
            node.addChild(shadow(width: radius * 2))
            let portrait = bossSprite(texture, height: 75)
            node.addChild(portrait)
            if !reducedMotion, spec.storyCharacterID == "anima" {
                portrait.run(
                    .repeatForever(
                        .sequence([
                            .moveBy(x: 0, y: 4, duration: 0.9),
                            .moveBy(x: 0, y: -4, duration: 0.9),
                        ])
                    )
                )
            }
            world.addChild(node)
            enemies.append(
                Opponent(spec: spec, node: node, health: spec.health)
            )
            return
        }

        let silhouette = CGMutablePath()
        silhouette.move(to: CGPoint(x: -radius, y: -radius))
        silhouette.addQuadCurve(
            to: CGPoint(x: radius, y: -radius),
            control: CGPoint(x: 0, y: -radius * 0.35)
        )
        silhouette.addLine(to: CGPoint(x: radius, y: 1))
        silhouette.addQuadCurve(
            to: CGPoint(x: -radius, y: 1),
            control: CGPoint(x: 0, y: radius * 2.45)
        )
        silhouette.closeSubpath()
        let node = GroundNode()
        node.groundPosition = point
        node.addChild(shadow(width: radius * 2))
        let ghost = SKShapeNode(path: silhouette)
        ghost.fillColor = color(spec.color)
        ghost.strokeColor = .white.withAlphaComponent(0.8)
        ghost.glowWidth = 2
        ghost.position.y = radius + 3
        ghost.zPosition = 1
        node.addChild(ghost)
        for x in [-radius * 0.36, radius * 0.36] {
            let eye = SKShapeNode(ellipseOf: CGSize(width: 3, height: 5))
            eye.position = CGPoint(x: x, y: radius * 0.38)
            eye.fillColor = .black
            eye.strokeColor = .clear
            ghost.addChild(eye)
        }
        if spec.bossName != nil {
            let crown = SKShapeNode(
                path: CGPath(
                    rect: CGRect(x: -10, y: -3, width: 20, height: 6),
                    transform: nil
                )
            )
            crown.position.y = radius * 1.65 + 8
            crown.fillColor = .yellow
            crown.strokeColor = .white
            crown.zPosition = 2
            node.addChild(crown)
        }
        world.addChild(node)
        enemies.append(Opponent(spec: spec, node: node, health: spec.health))
    }

    private func storyBossTexture(for spec: AdventureData.Enemy) -> SKTexture? {
        guard mode == .story, let id = spec.storyCharacterID else { return nil }
        return bossTextures[id]
    }

    private func bossSprite(_ texture: SKTexture, height: CGFloat)
        -> SKSpriteNode
    {
        let size = texture.size()
        let sprite = SKSpriteNode(
            texture: texture,
            size: CGSize(
                width: height * size.width / size.height,
                height: height
            )
        )
        sprite.anchorPoint = CGPoint(x: 0.5, y: 0.10)
        sprite.zPosition = 2
        return sprite
    }

    private func updateBoss(
        at index: Int,
        toward playerCell: Cell,
        elapsed: TimeInterval
    ) {
        let enemy = enemies[index]
        enemies[index].attackTime = max(0, enemy.attackTime - elapsed)

        if let pending = enemy.pendingAttack {
            guard enemies[index].attackTime == 0 else { return }
            enemies[index].pendingAttack = nil
            enemies[index].attackTime = pending.attack.cooldown
            if let landing = pending.landing {
                enemy.node.groundPosition = landing
            }
            for case let area as SKShapeNode in pending.marker.children {
                area.fillColor = area.strokeColor.withAlphaComponent(0.45)
            }
            if reducedMotion {
                pending.marker.run(
                    .sequence([.wait(forDuration: 0.16), .removeFromParent()])
                )
            } else {
                pending.marker.run(
                    .sequence([
                        .fadeOut(withDuration: 0.24), .removeFromParent(),
                    ])
                )
            }

            if invulnerability <= 0,
                pending.hazards.contains(where: {
                    $0.contains(player.groundPosition)
                        && clearPath(to: $0.origin)
                })
            {
                takeDamage(enemy.spec.damage)
            }
            return
        }

        let profile = enemy.spec.bossProfile ?? .standard
        let attacks = profile.attacks(
            healthFraction: Double(enemy.health) / Double(enemy.spec.health)
        )
        let attack = attacks[enemy.attackIndex % attacks.count]
        let origin = enemy.node.groundPosition
        if separation(origin, player.groundPosition) <= attack.range,
            clearPath(to: origin)
        {
            guard enemies[index].attackTime == 0 else { return }
            let pending = bossWindup(for: enemy, attack: attack)
            enemies[index].pendingAttack = pending
            enemies[index].attackTime = attack.windup
            enemies[index].attackIndex += 1
            world.addChild(pending.marker)
        } else {
            moveEnemy(enemy, toward: playerCell, elapsed: elapsed)
        }
    }

    private func bossWindup(for enemy: Opponent, attack: BossProfile.Attack)
        -> BossWindup
    {
        let origin = enemy.node.groundPosition
        let target = player.groundPosition
        let distance = separation(origin, target)
        let direction =
            distance > 0
            ? CGVector(
                dx: (target.x - origin.x) / distance,
                dy: (target.y - origin.y) / distance
            )
            : CGVector(dx: 1, dy: 0)
        let range = CGFloat(attack.range)
        let width = CGFloat(attack.width ?? 20)
        let hazards: [BossHazard]
        var landing: CGPoint?
        var clones: [CGPoint] = []
        switch attack.pattern {
        case .pulse:
            hazards = [.circle(center: origin, radius: range)]
        case .ring:
            hazards = [
                .ring(center: origin, outer: range, inner: range - width)
            ]
        case .beam:
            hazards = [
                .lane(
                    origin: origin,
                    direction: direction,
                    length: range,
                    halfWidth: width
                )
            ]
        case .shadowStep:
            // Lock all three silhouettes to the floor before the player reacts.
            let offset = width * 1.8
            let side = CGVector(
                dx: direction.dy * offset,
                dy: -direction.dx * offset
            )
            clones = [
                CGPoint(x: target.x + side.dx, y: target.y + side.dy),
                CGPoint(x: target.x - side.dx, y: target.y - side.dy),
            ].filter { canStand(at: $0, radius: min(enemy.spec.radius, 13)) }
            landing =
                clones.first
                ?? (canStand(at: target, radius: 13) ? target : nil)
            hazards = ([target] + clones).map {
                .circle(center: $0, radius: width)
            }
        }

        let marker = SKNode()
        marker.name = "boss-telegraph"
        marker.zPosition = 1
        let accent = color(enemy.spec.color)
        for hazard in hazards {
            let area = SKShapeNode(path: hazard.path { Self.project($0) })
            area.strokeColor = accent
            area.fillColor = accent.withAlphaComponent(0.25)
            area.lineWidth = 2
            marker.addChild(area)
        }
        if let texture = storyBossTexture(for: enemy.spec) {
            for point in clones {
                let clone = bossSprite(texture, height: 62)
                clone.name = "shadow-clone"
                clone.position = Self.project(point)
                clone.alpha = 0.37
                marker.addChild(clone)
            }
        }
        return BossWindup(
            attack: attack,
            hazards: hazards,
            marker: marker,
            landing: landing
        )
    }

    private func moveEnemy(
        _ enemy: Opponent,
        toward playerCell: Cell,
        elapsed: TimeInterval
    ) {
        let cell = Cell(enemy.node.groundPosition)
        let target: CGPoint
        if cell == playerCell {
            target = player.groundPosition
        } else if let steps = distance[cell],
            let next = cell.neighbors.first(where: { distance[$0] == steps - 1 }
            )
        {
            target = next.center
        } else {
            return
        }

        let length = separation(target, enemy.node.groundPosition)
        guard length > 0.1 else { return }
        let direction = CGVector(
            dx: (target.x - enemy.node.groundPosition.x) / length,
            dy: (target.y - enemy.node.groundPosition.y) / length
        )
        move(
            enemy.node,
            delta: direction,
            by: min(length, enemy.spec.speed * elapsed),
            radius: min(enemy.spec.radius, 13)
        )
    }

    // One distance field serves all enemies and is rebuilt only when the player enters a new tile.
    private func routeEnemies(from start: Cell) {
        routedFrom = start
        distance = [start: 0]
        var queue = [start]
        var index = 0
        while index < queue.count {
            let current = queue[index]
            let steps = distance[current, default: 0]
            for neighbor in current.neighbors
            where walkable.contains(neighbor) && distance[neighbor] == nil {
                distance[neighbor] = steps + 1
                queue.append(neighbor)
            }
            index += 1
        }
    }

    private func move(
        _ node: GroundNode,
        delta: CGVector,
        by amount: CGFloat,
        radius: CGFloat
    ) {
        let nextX = CGPoint(
            x: node.groundPosition.x + delta.dx * amount,
            y: node.groundPosition.y
        )
        let phasing =
            node === player && isGhost
            && (data.tutorial == nil
                || [.wall, .ghostAttack].contains(tutorialStep))
        if canStand(at: nextX, radius: radius, phasing: phasing) {
            node.groundPosition = nextX
        }
        let nextY = CGPoint(
            x: node.groundPosition.x,
            y: node.groundPosition.y + delta.dy * amount
        )
        if canStand(at: nextY, radius: radius, phasing: phasing) {
            node.groundPosition = nextY
        }
    }

    private func canStand(
        at point: CGPoint,
        radius: CGFloat,
        phasing: Bool = false
    ) -> Bool {
        let allowed = phasing ? phaseable : walkable
        for x in [-radius, radius] {
            for y in [-radius, radius]
            where !allowed.contains(
                Cell(CGPoint(x: point.x + x, y: point.y + y))
            ) {
                return false
            }
        }
        return true
    }

    private func clearPath(to end: CGPoint) -> Bool {
        let start = player.groundPosition
        let steps = max(1, Int(ceil(separation(start, end) / 5)))
        return (0...steps).allSatisfy {
            let progress = CGFloat($0) / CGFloat(steps)
            return walkable.contains(
                Cell(
                    CGPoint(
                        x: start.x + (end.x - start.x) * progress,
                        y: start.y + (end.y - start.y) * progress
                    )
                )
            )
        }
    }

    private func takeDamage(_ amount: Int) {
        guard !storyDialoguePending else { return }
        health = max(0, health - amount)
        invulnerability = 1.5
        player.run(
            .sequence([
                .fadeAlpha(to: 0.45, duration: 0.12),
                .fadeIn(withDuration: 0.2),
            ])
        )
        if health == 0 {
            stopFlightTrail()
            phase = .defeated
            movement = .zero
        }
        publish()
    }

    private func look(x: CGFloat, y: CGFloat) {
        guard hypot(x, y) > 0.08 else { return }
        if abs(x) > abs(y) {
            heading = .side
            facesLeft = x < 0
        } else {
            heading = y > 0 ? .back : .front
            facesLeft = false
        }
    }

    private func updatePose(distance: CGFloat) {
        guard let poses = textures[form.artwork]?[heading] else { return }
        let texture: SKTexture
        if attackAnimation > 0, poses.attack.count >= 2 {
            walkDistance = 0
            texture = poses.attack[attackAnimation > 0.13 ? 0 : 1]
        } else if distance > 0.05, !isFlying, lift < 1, !transforming,
            !poses.walk.isEmpty
        {
            let stridePerFrame: CGFloat = 10
            let frame = Int(walkDistance / stridePerFrame)
            walkDistance = (walkDistance + distance).truncatingRemainder(
                dividingBy: stridePerFrame * CGFloat(poses.walk.count)
            )
            texture = poses.walk[frame]
        } else {
            walkDistance = 0
            texture = poses.idle
        }

        if artwork.texture !== texture { artwork.texture = texture }
        artwork.xScale = facesLeft ? -1 : 1
    }

    private func updateGhostAppearance() {
        artwork.shader =
            isInvisible ? invisibilityShader : (isGhost ? ghostShader : nil)
    }

    private func updateArtwork() {
        updateGhostAppearance()
        artwork.alpha = 1
        walkDistance = 0
        attackAnimation = 0
        updatePose(distance: 0)
        if !isGhost { player.zPosition = Self.depth(at: player.groundPosition) }
    }

    private func updatePortal() {
        let accent = color(data.levels[levelIndex].portal)
        portal.strokeColor =
            portalOpen ? accent : accent.withAlphaComponent(0.28)
        portal.fillColor = accent.withAlphaComponent(portalOpen ? 0.36 : 0.08)
        portal.glowWidth = portalOpen ? 5 : 0
    }

    private func publish() {
        let snapshot = status
        guard snapshot != lastStatus else { return }
        lastStatus = snapshot
        onStatus?(snapshot)
    }

    private func separation(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        hypot(a.x - b.x, a.y - b.y)
    }

    private func color(_ hex: String) -> SKColor {
        let rgb = UInt32(hex, radix: 16) ?? 0
        return SKColor(
            red: CGFloat((rgb >> 16) & 255) / 255,
            green: CGFloat((rgb >> 8) & 255) / 255,
            blue: CGFloat(rgb & 255) / 255,
            alpha: 1
        )
    }
}
