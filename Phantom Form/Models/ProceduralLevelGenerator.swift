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

    // MARK: - Environment

    private struct Environment {

        let name: String
        let floor: String
        let wall: String
        let portal: String
        let wallHeight: Double
    }

    private static let environments: [Environment] = [

        .init(
            name: "Schwellenlabor",
            floor: "162C3C",
            wall: "285063",
            portal: "82FFD0",
            wallHeight: 32
        ),

        .init(
            name: "Kristallminen",
            floor: "2B2243",
            wall: "554470",
            portal: "DEB4FF",
            wallHeight: 38
        ),

        .init(
            name: "Nebelzitadelle",
            floor: "19372F",
            wall: "356454",
            portal: "ACFF90",
            wallHeight: 44
        ),

        .init(
            name: "Phantomdimension",
            floor: "102C26",
            wall: "285C48",
            portal: "00E5FF",
            wallHeight: 48
        ),

        .init(
            name: "Verlorenes Heiligtum",
            floor: "221C38",
            wall: "493B68",
            portal: "A78BFA",
            wallHeight: 50
        ),
    ]

    // MARK: - Error

    enum GenerationError: LocalizedError {

        case missingBoss
        case insufficientRooms

        var errorDescription: String? {
            switch self {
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
        levelCount: Int = 5
    ) throws -> [AdventureData.Level] {

        try (0..<min(max(levelCount, 1), 30)).map { index in

            try generateLevel(
                campaign: campaign,
                difficulty: index + 1
            )
        }
    }

    // MARK: - Level

    static func generateLevel(
        campaign: AdventureData.Campaign,
        difficulty: Int = 1
    ) throws -> AdventureData.Level {

        let difficulty = min(max(difficulty, 1), 30)

        let width = min(40, 25 + difficulty * 2)
        let height = min(64, 37 + difficulty * 3)
        let roomCount = min(12, 4 + difficulty)

        let environment = environments.randomElement()!

        let regularEnemies = campaign.enemies.filter {
            $0.bossName == nil
        }

        let bosses = campaign.enemies.filter {
            $0.bossName != nil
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

            let enemyCount = min(6, 2 + difficulty)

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
