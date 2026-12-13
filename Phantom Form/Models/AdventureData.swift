//
//  AdventureData.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import Foundation

nonisolated struct AdventureData {
    private struct Characters: Decodable {
        let player: Player
        let recruits: [Fighter]
    }

    struct Campaign {
        let player: Player
        let enemies: [Enemy]
        let recruits: [Fighter]
        let skins: [Skin]

        var fighters: [Fighter] {
            [Fighter(id: "mika", price: 0, style: .classic, player: player)]
                + recruits
        }
    }

    struct Fighter: Decodable, Identifiable {
        let id: String
        let price: Int
        let style: FighterStyle
        let player: Player
    }

    struct Skin: Decodable, Identifiable {
        let id: String
        let name: String
        let price: Int
        let style: FighterStyle
    }

    struct Player: Decodable {
        let name: String
        let health: Int
        let human: Form
        let ghost: Form
        let ghostDuration: Double

        let hair: HairAppearance?

        var resolvedHair: HairAppearance {
            hair ?? .standard
        }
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
        var bossProfile: BossProfile? = nil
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

    static func load(mode: GameMode = .story, bundle: Bundle = .main) throws
        -> Self
    {
        let campaign = try loadCampaign(bundle: bundle)
        let levels: [Level]
        switch mode {
        case .story:
            levels = try decode("Levels", as: [Level].self, bundle: bundle)
        case .dungeon:
            levels = try ProceduralLevelGenerator.generateCampaign(
                campaign: campaign
            )
        }

        let allowed = Set(["#", ".", "P", "O"] + campaign.enemies.map(\.tile))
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

    static func loadCampaign(bundle: Bundle = .main) throws -> Campaign {
        let characters = try decode(
            "Characters",
            as: Characters.self,
            bundle: bundle
        )
        let enemies = try decode("Enemies", as: [Enemy].self, bundle: bundle)
        let skins = try decode("Skins", as: [Skin].self, bundle: bundle)
        let campaign = Campaign(
            player: characters.player,
            enemies: enemies,
            recruits: characters.recruits,
            skins: skins
        )
        let tiles = campaign.enemies.map(\.tile)
        let reserved = ["#", ".", "P", "O"]
        let fighters = campaign.fighters
        let ids = fighters.map(\.id) + campaign.skins.map(\.id)
        guard Set(skins.map(\.id)).count == skins.count,
            skins.allSatisfy({
                !$0.id.isEmpty && (0...10_000).contains($0.price)
            }),
            skins.contains(where: { $0.id == "classic" && $0.price == 0 })
        else { throw DataError.invalid("Skins") }

        guard Set(ids).count == ids.count, ids.allSatisfy({ !$0.isEmpty }),
            campaign.recruits.allSatisfy({ (1...10_000).contains($0.price) }),
            fighters.allSatisfy({ fighter in
                let player = fighter.player
                return player.health > 0 && player.ghostDuration > 0
                    && [
                        player.resolvedHair.humanColor,
                        player.resolvedHair.ghostColor,
                    ].allSatisfy(isHex)
                    && player.human.artwork == .mikaHuman
                    && player.ghost.artwork == .mikaGhost
                    && [player.human, player.ghost].allSatisfy {
                        $0.speed > 0 && $0.damage > 0 && $0.range > 0
                            && $0.cooldown > 0
                    }
            })
        else { throw DataError.invalid("Characters") }

        guard Set(tiles).count == tiles.count,
            campaign.enemies.allSatisfy({
                $0.tile.count == 1 && !reserved.contains($0.tile)
                    && $0.health > 0
                    && $0.speed > 0 && $0.damage > 0
                    && (4...22).contains($0.radius)
                    && (0...100).contains($0.charge)
                    && isHex($0.color)
                    && ($0.bossProfile.map { $0.isValid } ?? true)
                    && ($0.bossProfile == nil || $0.bossName != nil)
            })
        else { throw DataError.invalid("Enemies") }

        return campaign
    }

    private static func decode<T: Decodable>(
        _ name: String,
        as type: T.Type,
        bundle: Bundle
    ) throws -> T {
        guard let url = bundle.url(forResource: name, withExtension: "json")
        else {
            throw DataError.invalid(name)
        }
        do {
            return try JSONDecoder().decode(type, from: Data(contentsOf: url))
        } catch {
            throw DataError.invalid(name)
        }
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
