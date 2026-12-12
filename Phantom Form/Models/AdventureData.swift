//
//  AdventureData.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import Foundation

nonisolated struct AdventureData {
    struct Campaign: Decodable {
        let player: Player
        let enemies: [Enemy]
    }

    struct Player: Decodable {
        let name: String
        let health: Int
        let human: Form
        let ghost: Form
        let ghostDuration: Double
    }

    struct Form: Decodable {
        let artwork: Artwork
        let speed: Double
        let damage: Int
        let range: Double
        let cooldown: Double

        enum Artwork: String, Decodable {
            case mikaHuman, mikaGhost
        }
    }

    struct Enemy: Decodable {
        let tile: String
        let color: String
        let health: Int
        let speed: Double
        let damage: Int
        let radius: Double
        let charge: Int
        let bossName: String?
    }

    struct Level: Decodable {
        let name: String
        let floor: String
        let wall: String
        let portal: String
        let wallHeight: Double
        let map: [String]
    }

    let campaign: Campaign
    let levels: [Level]

    static func load(bundle: Bundle = .main) throws -> Self {
        func decode<T: Decodable>(_ name: String, as type: T.Type) throws -> T {
            guard let url = bundle.url(forResource: name, withExtension: "json")
            else {
                throw DataError.invalid(name)
            }
            return try JSONDecoder().decode(type, from: Data(contentsOf: url))
        }

        let campaign = try decode("Characters", as: Campaign.self)
        let levels = try decode("Levels", as: [Level].self)
        let tiles = campaign.enemies.map(\.tile)
        let reserved = ["#", ".", "P", "O"]
        guard campaign.player.health > 0, campaign.player.ghostDuration > 0,
            [campaign.player.human, campaign.player.ghost].allSatisfy({
                $0.speed > 0 && $0.damage > 0 && $0.range > 0 && $0.cooldown > 0
            }),
            Set(tiles).count == tiles.count,
            campaign.enemies.allSatisfy({
                $0.tile.count == 1 && !reserved.contains($0.tile)
                    && $0.health > 0
                    && $0.speed > 0 && $0.damage > 0
                    && (4...22).contains($0.radius)
                    && (0...100).contains($0.charge)
                    && isHex($0.color)
            })
        else {
            throw DataError.invalid("Characters")
        }

        let allowed = Set(reserved + tiles)
        guard !levels.isEmpty else { throw DataError.invalid("Levels") }
        for level in levels {
            let cells = level.map.flatMap { $0.map(String.init) }
            guard let width = level.map.first?.count, (3...40).contains(width),
                (3...64).contains(level.map.count),
                level.map.allSatisfy({ $0.count == width }),
                (20...55).contains(level.wallHeight),
                [level.floor, level.wall, level.portal].allSatisfy(isHex),
                cells.allSatisfy(allowed.contains),
                cells.filter({ $0 == "P" }).count == 1,
                cells.filter({ $0 == "O" }).count == 1,
                cells.filter({ tile in
                    campaign.enemies.contains {
                        $0.tile == tile && $0.bossName != nil
                    }
                }).count == 1
            else {
                throw DataError.invalid(level.name)
            }
        }
        return Self(campaign: campaign, levels: levels)
    }

    private static func isHex(_ value: String) -> Bool {
        value.count == 6 && UInt32(value, radix: 16) != nil
    }

    private enum DataError: LocalizedError {
        case invalid(String)

        var errorDescription: String? {
            switch self {
            case .invalid(let name):
                "Spieldaten fehlen oder sind ungültig (\(name))."
            }
        }
    }
}
