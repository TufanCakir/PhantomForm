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
        let boss: BossStatus?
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
        var pulseTime: TimeInterval = 0
        var pulseMarker: SKShapeNode?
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
                    BossStatus(
                        name: $0,
                        health: enemy.health,
                        maxHealth: enemy.spec.health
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
            boss: boss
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
        fighter: AdventureData.Player? = nil
    ) {
        self.data = data
        self.textures = textures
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
        health = fighter.health
        if phase == .finished {
            levelIndex = 0
        }
        isGhost = false
        loadLevel()
    }

    func transform() {
        guard phase == .playing, !transforming, !isGhost, ghostCharge == 100
        else { return }
        ghostCharge = 0
        changeForm(toGhost: true)
    }

    func toggleFlight() {
        guard phase == .playing, isGhost, !transforming else { return }
        isFlying.toggle()
        publish()
    }

    func toggleInvisibility() {
        guard phase == .playing, isGhost, !transforming else { return }
        isInvisible.toggle()

        if isInvisible {
            // Lose the current target and cancel attacks that were still being aimed.
            for index in enemies.indices {
                enemies[index].engaged = false
                enemies[index].pulseMarker?.removeFromParent()
                enemies[index].pulseMarker = nil
                enemies[index].pulseTime = 0
            }
        }

        updateGhostAppearance()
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
    }

    func attack() {
        guard phase == .playing, !transforming, attackCooldown <= 0 else {
            return
        }
        attackCooldown = form.cooldown

        let target = enemies.indices
            .filter { index in
                let point = enemies[index].node.groundPosition
                return separation(player.groundPosition, point) <= form.range
                    && clearPath(to: point)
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
                if !isGhost {
                    ghostCharge = min(100, ghostCharge + defeated.spec.charge)
                }
                onProgress?(
                    .defeatedEnemy(isBoss: defeated.spec.bossName != nil)
                )
                defeated.pulseMarker?.removeFromParent()
                node.removeFromParent()
                updatePortal()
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
        guard phase == .playing else { return }

        defer { publish() }
        if isGhost, !transforming {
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
        if !isInvisible { updateEnemies(elapsed: elapsed) }
        guard phase == .playing else { return }

        if enemies.isEmpty,
            separation(player.groundPosition, portalAnchor.groundPosition) < 14
        {
            onProgress?(.leftLevel(number: levelIndex + 1))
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

    private func updateEnemies(elapsed: TimeInterval) {
        let playerCell = Cell(player.groundPosition)
        if routedFrom != playerCell {
            routeEnemies(from: playerCell)
        }

        for index in enemies.indices {
            let steps =
                distance[Cell(enemies[index].node.groundPosition)] ?? Int.max
            let isBoss = enemies[index].spec.bossName != nil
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

    private func loadLevel() {
        world.removeAllChildren()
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
        lastSafeGround = player.groundPosition
        portal.lineWidth = 2
        world.addChild(portalAnchor)
        updatePortal()
        world.addChild(player)
        updateArtwork()
        updateCamera()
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

    private func updateBoss(
        at index: Int,
        toward playerCell: Cell,
        elapsed: TimeInterval
    ) {
        let enemy = enemies[index]
        let origin = enemy.node.groundPosition

        let profile = enemy.spec.bossProfile ?? .standard

        let range = CGFloat(profile.range)

        // MARK: - Execute Attack

        if let marker = enemy.pulseMarker {

            enemies[index].pulseTime -= elapsed

            guard enemies[index].pulseTime <= 0 else {
                return
            }

            enemies[index].pulseMarker = nil
            enemies[index].pulseTime = profile.cooldown

            marker.fillColor = .red.withAlphaComponent(0.55)

            marker.run(
                .sequence([
                    .fadeOut(withDuration: 0.25),
                    .removeFromParent(),
                ])
            )

            if invulnerability <= 0,
                separation(origin, player.groundPosition) <= range,
                clearPath(to: origin)
            {

                takeDamage(enemy.spec.damage)
            }

            return
        }

        // MARK: - Cooldown

        enemies[index].pulseTime = max(
            0,
            enemy.pulseTime - elapsed
        )

        // MARK: - Prepare Attack

        if separation(origin, player.groundPosition) <= range,
            clearPath(to: origin)
        {

            guard enemies[index].pulseTime == 0 else {
                return
            }

            let marker = SKShapeNode(
                ellipseOf: CGSize(
                    width: range * 2,
                    height: range * 2 * Self.pitch
                )
            )

            let accent = color(enemy.spec.color)

            marker.position = Self.project(origin)
            marker.zPosition = 1
            marker.strokeColor = accent
            marker.lineWidth = 2
            marker.fillColor = accent.withAlphaComponent(0.24)

            world.addChild(marker)

            enemies[index].pulseMarker = marker
            enemies[index].pulseTime = profile.windup

        } else {

            moveEnemy(
                enemy,
                toward: playerCell,
                elapsed: elapsed
            )
        }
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
        let phasing = node === player && isGhost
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
        health = max(0, health - amount)
        invulnerability = 0.85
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
            enemies.isEmpty ? accent : accent.withAlphaComponent(0.28)
        portal.fillColor = accent.withAlphaComponent(
            enemies.isEmpty ? 0.36 : 0.08
        )
        portal.glowWidth = enemies.isEmpty ? 5 : 0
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
