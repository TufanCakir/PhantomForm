//
//  AdventureScene.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import SpriteKit

@MainActor
final class AdventureScene: SKScene {
    enum Phase: Equatable {
        case playing, defeated, finished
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
    }

    var movement = CGVector.zero
    var onStatus: ((Status) -> Void)?

    private let data: AdventureData
    private let textures: [AdventureData.Form.Artwork: SKTexture]
    private let reducedMotion: Bool
    private let world = SKNode()
    private let followCamera = SKCameraNode()
    private let player = GroundNode()
    private let artwork = SKSpriteNode()
    private let portalAnchor = GroundNode()
    private let portal = SKShapeNode(ellipseOf: CGSize(width: 24, height: 36))
    private var mapBounds = CGRect.zero
    private var walkable = Set<Cell>()
    private var enemies: [Opponent] = []
    private var distance: [Cell: Int] = [:]
    private var routedFrom: Cell?
    private var levelIndex = 0
    private var health: Int
    private var isGhost = false
    private var transforming = false
    private var phase = Phase.playing
    private var previousTime: TimeInterval?
    private var attackCooldown: TimeInterval = 0
    private var invulnerability: TimeInterval = 0
    private var facing = CGVector(dx: 0, dy: 1)

    var status: Status {
        Status(
            level: data.levels[levelIndex].name,
            levelNumber: levelIndex + 1,
            levelCount: data.levels.count,
            health: health,
            maxHealth: data.campaign.player.health,
            enemies: enemies.count,
            isGhost: isGhost,
            transforming: transforming,
            phase: phase
        )
    }

    private var form: AdventureData.Form {
        isGhost ? data.campaign.player.ghost : data.campaign.player.human
    }

    init(
        data: AdventureData,
        textures: [AdventureData.Form.Artwork: SKTexture],
        reducedMotion: Bool
    ) {
        self.data = data
        self.textures = textures
        self.reducedMotion = reducedMotion
        health = data.campaign.player.health
        super.init(size: CGSize(width: 360, height: 480))
        scaleMode = .resizeFill
        addChild(world)
        addChild(followCamera)
        camera = followCamera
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
        health = data.campaign.player.health
        if phase == .finished {
            levelIndex = 0
        }
        isGhost = false
        loadLevel()
    }

    func transform() {
        guard phase == .playing, !transforming else { return }
        guard !reducedMotion else {
            isGhost.toggle()
            updateArtwork()
            publish()
            return
        }

        transforming = true
        let nextForm =
            isGhost ? data.campaign.player.human : data.campaign.player.ghost
        let reveal = SKCropNode()
        reveal.position = artwork.position
        reveal.zPosition = 1

        let nextArtwork = SKSpriteNode(
            texture: textures[nextForm.artwork],
            size: artwork.size
        )
        nextArtwork.xScale = artwork.xScale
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
                    self.isGhost.toggle()
                    self.updateArtwork()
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

        let origin = Self.project(player.groundPosition, height: 15)
        let end: CGPoint
        if let target {
            let node = enemies[target].node
            end = Self.project(node.groundPosition, height: 10)
            enemies[target].health -= form.damage
            if enemies[target].health <= 0 {
                enemies.remove(at: target)
                node.removeFromParent()
                updatePortal()
                publish()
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
    }

    override func update(_ currentTime: TimeInterval) {
        let elapsed =
            previousTime.map { min(0.05, max(0, currentTime - $0)) } ?? 0
        previousTime = currentTime
        guard phase == .playing else { return }

        attackCooldown -= elapsed
        invulnerability -= elapsed
        if movement != .zero, !transforming {
            let groundDelta = CGVector(
                dx: movement.dx - Self.shear * movement.dy / Self.pitch,
                dy: movement.dy / Self.pitch
            )
            let length = hypot(groundDelta.dx, groundDelta.dy)
            facing = CGVector(
                dx: movement.dx / hypot(movement.dx, movement.dy),
                dy: movement.dy / hypot(movement.dx, movement.dy)
            )
            let strength = min(1, hypot(movement.dx, movement.dy))
            let direction = CGVector(
                dx: groundDelta.dx / length,
                dy: groundDelta.dy / length
            )
            if abs(movement.dx) > 0.15 {
                artwork.xScale = movement.dx < 0 ? -1 : 1
            }
            move(
                player,
                delta: direction,
                by: form.speed * elapsed * strength,
                radius: 8
            )
        }

        updateCamera(elapsed: elapsed)
        let playerCell = Cell(player.groundPosition)
        if routedFrom != playerCell {
            routeEnemies(from: playerCell)
        }

        for enemy in enemies {
            moveEnemy(enemy, toward: playerCell, elapsed: elapsed)
            if invulnerability <= 0,
                separation(enemy.node.groundPosition, player.groundPosition)
                    < enemy.spec
                    .radius + 8,
                clearPath(to: enemy.node.groundPosition)
            {
                takeDamage(enemy.spec.damage)
                if phase != .playing { return }
            }
        }

        if enemies.isEmpty,
            separation(player.groundPosition, portalAnchor.groundPosition) < 14
        {
            if levelIndex + 1 == data.levels.count {
                phase = .finished
                movement = .zero
                publish()
            } else {
                levelIndex += 1
                loadLevel()
            }
        }
    }

    private func loadLevel() {
        world.removeAllChildren()
        player.removeAllActions()
        player.children.forEach { child in
            if child === artwork { return }
            child.removeFromParent()
        }
        player.addChild(shadow(width: 24))
        player.alpha = 1
        artwork.xScale = 1
        walkable.removeAll()
        enemies.removeAll()
        routedFrom = nil
        movement = .zero
        facing = CGVector(dx: 0, dy: 1)
        attackCooldown = 0
        invulnerability = 0
        transforming = false
        phase = .playing

        let level = data.levels[levelIndex]
        let farCorner = Self.project(
            CGPoint(
                x: (level.map.first?.count ?? 0) * 30,
                y: level.map.count * 30
            ),
            height: 30
        )
        mapBounds = CGRect(
            origin: .zero,
            size: CGSize(width: farCorner.x, height: farCorner.y)
        )
        let floor = color(level.floor)
        let wall = color(level.wall)
        let enemyTypes = Dictionary(
            uniqueKeysWithValues: data.campaign.enemies.map { ($0.tile, $0) }
        )
        for (row, tiles) in level.map.reversed().enumerated() {
            for (column, tile) in tiles.enumerated() {
                let cell = Cell(column: column, row: row)
                if tile == "#" {
                    drawWall(at: cell, color: wall)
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
        2_000 - point.y
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        updateCamera()
    }

    private func updateCamera(elapsed: TimeInterval? = nil) {
        guard size.width > 0, size.height > 0 else { return }
        let zoom = min(310 / size.width, 350 / size.height)
        followCamera.setScale(zoom)
        let focus = Self.project(player.groundPosition, height: 25)
        let halfWidth = size.width * zoom / 2
        let halfHeight = size.height * zoom / 2
        let inset = mapBounds.insetBy(dx: halfWidth, dy: halfHeight)
        let target = CGPoint(
            x: mapBounds.width < 2 * halfWidth
                ? mapBounds.midX : min(inset.maxX, max(inset.minX, focus.x)),
            y: mapBounds.height < 2 * halfHeight
                ? mapBounds.midY : min(inset.maxY, max(inset.minY, focus.y))
        )
        let blend = reducedMotion ? 1 : elapsed.map { 1 - exp(-9 * $0) } ?? 1
        followCamera.position.x += (target.x - followCamera.position.x) * blend
        followCamera.position.y += (target.y - followCamera.position.y) * blend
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

    private func drawWall(at cell: Cell, color: SKColor) {
        let center = cell.center
        let a = Self.project(CGPoint(x: center.x - 15, y: center.y - 15))
        let b = Self.project(CGPoint(x: center.x + 15, y: center.y - 15))
        let c = Self.project(CGPoint(x: center.x + 15, y: center.y + 15))
        let d = Self.project(CGPoint(x: center.x - 15, y: center.y + 15))
        let height: CGFloat = 25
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
        world.addChild(node)
        enemies.append(Opponent(spec: spec, node: node, health: spec.health))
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
            radius: enemy.spec.radius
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
        if canStand(at: nextX, radius: radius) { node.groundPosition = nextX }
        let nextY = CGPoint(
            x: node.groundPosition.x,
            y: node.groundPosition.y + delta.dy * amount
        )
        if canStand(at: nextY, radius: radius) { node.groundPosition = nextY }
    }

    private func canStand(at point: CGPoint, radius: CGFloat) -> Bool {
        for x in [-radius, radius] {
            for y in [-radius, radius]
            where !walkable.contains(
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
            phase = .defeated
            movement = .zero
        }
        publish()
    }

    private func updateArtwork() {
        artwork.texture = textures[form.artwork]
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

    private func publish() { onStatus?(status) }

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
