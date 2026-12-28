//
//  ProceduralLevelGenerator.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import Foundation

nonisolated struct ProceduralLevelGenerator {

    // MARK: - Room

    private struct Room {

        let x: Int
        let y: Int
        let width: Int
        let height: Int

        var centerX: Int {
            x + width / 2
        }

        var centerY: Int {
            y + height / 2
        }

        func intersects(_ other: Room) -> Bool {
            x < other.x + other.width + 2 && x + width + 2 > other.x
                && y < other.y + other.height + 2 && y + height + 2 > other.y
        }
    }

    struct Configuration: Decodable {
        struct Level: Decodable {
            let width: Int
            let height: Int
            let rooms: Int
            let enemiesPerRoom: Int

            var isValid: Bool {
                (15...40).contains(width) && (15...64).contains(height)
                    && (2...12).contains(rooms)
                    && (0...20).contains(enemiesPerRoom)
            }
        }

        struct Environment: Decodable {
            let name: String
            let floor: String
            let wall: String
            let portal: String
            let wallHeight: Double

            var isValid: Bool {
                !name.isEmpty && (20...55).contains(wallHeight)
                    && [floor, wall, portal].allSatisfy {
                        $0.count == 6 && UInt32($0, radix: 16) != nil
                    }
            }
        }

        let levels: [Level]
        let environments: [Environment]

        var isValid: Bool {
            (1...30).contains(levels.count) && levels.allSatisfy(\.isValid)
                && !environments.isEmpty && environments.allSatisfy(\.isValid)
        }
    }

    // MARK: - Error

    enum GenerationError: LocalizedError {

        case invalidConfiguration
        case missingBoss
        case insufficientRooms

        var errorDescription: String? {
            switch self {
            case .invalidConfiguration:
                "Ungültige Einstellungen in dungeon_levels.json."
            case .missingBoss:
                "Es wurde kein Boss in Enemies.json gefunden."

            case .insufficientRooms:
                "Der Dungeon konnte nicht generiert werden."
            }
        }
    }

    // MARK: - Campaign

    static func generateCampaign(
        campaign: AdventureData.Campaign,
        configuration: Configuration
    ) throws -> [AdventureData.Level] {
        guard configuration.isValid else {
            throw GenerationError.invalidConfiguration
        }
        return try configuration.levels.enumerated().map { index, layout in
            guard let environment = configuration.environments.randomElement()
            else {
                throw GenerationError.invalidConfiguration
            }
            return try generateLevel(
                campaign: campaign,
                difficulty: index + 1,
                layout: layout,
                environment: environment
            )
        }
    }

    private static func generateLevel(
        campaign: AdventureData.Campaign,
        difficulty: Int,
        layout: Configuration.Level,
        environment: Configuration.Environment
    ) throws -> AdventureData.Level {
        let width = layout.width
        let height = layout.height
        let roomCount = layout.rooms

        let regularEnemies = campaign.enemies.filter {
            $0.bossName == nil && $0.inRandomDungeon != false
        }

        let bosses = campaign.enemies.filter {
            $0.bossName != nil && $0.inRandomDungeon != false
        }

        guard let boss = bosses.randomElement(),
            let bossTile = boss.tile.first
        else {
            throw GenerationError.missingBoss
        }

        var map = Array(
            repeating: Array(
                repeating: Character("#"),
                count: width
            ),
            count: height
        )

        var rooms: [Room] = []

        // MARK: - Generate Rooms

        for _ in 0..<500 {

            guard rooms.count < roomCount else {
                break
            }

            let roomWidth = Int.random(in: 5...9)
            let roomHeight = Int.random(in: 5...9)

            let room = Room(
                x: Int.random(
                    in: 1...(width - roomWidth - 1)
                ),
                y: Int.random(
                    in: 1...(height - roomHeight - 1)
                ),
                width: roomWidth,
                height: roomHeight
            )

            guard
                !rooms.contains(where: {
                    room.intersects($0)
                })
            else {
                continue
            }

            carveRoom(room, into: &map)

            if let previous = rooms.last {
                connect(
                    previous,
                    to: room,
                    map: &map
                )
            }

            rooms.append(room)
        }

        guard rooms.count >= 2,
            let start = rooms.first,
            let end = rooms.last
        else {
            throw GenerationError.insufficientRooms
        }

        // MARK: - Player

        map[start.centerY][start.centerX] = "P"

        // MARK: - Boss

        map[end.centerY][end.centerX] = bossTile

        // MARK: - Portal

        map[end.centerY][end.centerX + 1] = "O"

        // MARK: - Enemies

        for room in rooms.dropFirst().dropLast() {

            let enemyCount = layout.enemiesPerRoom

            var positions: [(x: Int, y: Int)] = []

            for y in room.y..<(room.y + room.height) {
                for x in room.x..<(room.x + room.width) {

                    if map[y][x] == "." {
                        positions.append((x, y))
                    }
                }
            }

            positions.shuffle()

            for position in positions.prefix(enemyCount) {

                guard let enemy = regularEnemies.randomElement(),
                    let tile = enemy.tile.first
                else {
                    break
                }

                map[position.y][position.x] = tile
            }
        }

        // MARK: - Level Data

        return AdventureData.Level(
            name: "\(environment.name) \(difficulty)",
            floor: environment.floor,
            wall: environment.wall,
            portal: environment.portal,
            wallHeight: environment.wallHeight,
            map: map.map { String($0) }
        )
    }

    // MARK: - Carve Room

    private static func carveRoom(
        _ room: Room,
        into map: inout [[Character]]
    ) {

        for y in room.y..<(room.y + room.height) {
            for x in room.x..<(room.x + room.width) {

                map[y][x] = "."
            }
        }
    }

    // MARK: - Connect Rooms

    private static func connect(
        _ first: Room,
        to second: Room,
        map: inout [[Character]]
    ) {

        let x1 = first.centerX
        let y1 = first.centerY

        let x2 = second.centerX
        let y2 = second.centerY

        if Bool.random() {

            horizontal(
                from: x1,
                to: x2,
                y: y1,
                map: &map
            )

            vertical(
                from: y1,
                to: y2,
                x: x2,
                map: &map
            )

        } else {

            vertical(
                from: y1,
                to: y2,
                x: x1,
                map: &map
            )

            horizontal(
                from: x1,
                to: x2,
                y: y2,
                map: &map
            )
        }
    }

    // MARK: - Horizontal Corridor

    private static func horizontal(
        from x1: Int,
        to x2: Int,
        y: Int,
        map: inout [[Character]]
    ) {

        for x in min(x1, x2)...max(x1, x2) {
            for offset in -1...1 {
                map[y + offset][x] = "."
            }
        }
    }

    // MARK: - Vertical Corridor

    private static func vertical(
        from y1: Int,
        to y2: Int,
        x: Int,
        map: inout [[Character]]
    ) {

        for y in min(y1, y2)...max(y1, y2) {
            for offset in -1...1 {
                map[y][x + offset] = "."
            }
        }
    }
}
