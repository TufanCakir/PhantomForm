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
        let storyCast: [StoryCharacter]?
    }

    struct Campaign {
        let player: Player
        let enemies: [Enemy]
        let recruits: [Fighter]
        let skins: [Skin]
        var storyCast: [StoryCharacter] = []

        var fighters: [Fighter] {
            [Fighter(id: "mika", price: 0, style: .classic, player: player)]
                + recruits
        }
    }

    struct StoryCharacter: Decodable, Identifiable, Equatable, Sendable {
        enum Portrait: String, Decodable, Sendable {
            case mika
            case anima
            case umbra
            case nox
            case sonus
        }

        let id: String
        let name: String
        var surname: String? = nil

        let title: String
        let description: String
        let portrait: Portrait
        let accent: String

        var fullName: String {
            guard let surname,
                !surname.isEmpty
            else {
                return name
            }

            return "\(name) \(surname)"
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
        var surname: String? = nil

        let health: Int
        let human: Form
        let ghost: Form
        let ghostDuration: Double

        let hair: HairAppearance?

        var fullName: String {
            guard let surname,
                !surname.trimmingCharacters(
                    in: .whitespacesAndNewlines
                ).isEmpty
            else {
                return name
            }

            return "\(name) \(surname)"
        }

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
        var inRandomDungeon: Bool? = nil
        var bossProfile: BossProfile? = nil
        var storyCharacterID: String? = nil

        var bossID: String { storyCharacterID ?? tile }
    }

    struct Level: Decodable {
        let name: String
        let floor: String
        let wall: String
        let portal: String
        let wallHeight: Double
        let map: [String]
        var storyCharacterID: String? = nil
    }

    let campaign: Campaign
    let levels: [Level]
    var tutorial: TutorialData? = nil
    var story: StoryData? = nil

    static func load(mode: GameMode = .story, bundle: Bundle = .main) throws
        -> Self
    {
        try load(
            mode: mode,
            campaign: loadCampaign(bundle: bundle),
            bundle: bundle
        )
    }

    private struct DungeonFile: Decodable {
        let levels: [Level]
        let generator: ProceduralLevelGenerator.Configuration
    }

    private struct PrologueEntry: Decodable {
        let level: Level
        let tutorial: TutorialData?

        private enum CodingKeys: String, CodingKey { case tutorial }

        init(from decoder: Decoder) throws {
            level = try Level(from: decoder)
            let fields = try decoder.container(keyedBy: CodingKeys.self)
            tutorial = try fields.decodeIfPresent(
                TutorialData.self,
                forKey: .tutorial
            )
        }
    }

    static func load(mode: GameMode, campaign: Campaign, bundle: Bundle = .main)
        throws -> Self
    {
        switch mode {
        case .story:
            let levels = try GameJSON.storyLevels.decode(
                [Level].self,
                bundle: bundle
            )
            let chapters = try GameJSON.story.decode(
                StoryData.self,
                bundle: bundle
            )
            guard
                chapters.isValid(
                    levelCount: levels.count,
                    cast: campaign.storyCast
                )
            else {
                throw DataError.invalid(GameJSON.story.filename)
            }
            return try validated(
                campaign: campaign,
                levels: levels,
                resource: .storyLevels,
                story: chapters
            )
        case .dungeon:
            let file = try GameJSON.dungeonLevels.decode(
                DungeonFile.self,
                bundle: bundle
            )
            let levels = try ProceduralLevelGenerator.generateCampaign(
                campaign: campaign,
                configuration: file.generator
            )
            return try validated(
                campaign: campaign,
                levels: levels,
                resource: .dungeonLevels
            )
        case .tutorial:
            let entries = try GameJSON.prologueLevels.decode(
                [PrologueEntry].self,
                bundle: bundle
            )
            guard let first = entries.first else {
                throw DataError.invalid(GameJSON.prologueLevels.filename)
            }
            return try loadPrologue(first, campaign: campaign, bundle: bundle)
        }
    }

    static func loadDungeonLevels(campaign: Campaign, bundle: Bundle = .main)
        throws -> Self
    {
        let file = try GameJSON.dungeonLevels.decode(
            DungeonFile.self,
            bundle: bundle
        )
        return try validated(
            campaign: campaign,
            levels: file.levels,
            resource: .dungeonLevels
        )
    }

    static func loadPrologues(campaign: Campaign, bundle: Bundle = .main) throws
        -> [Self]
    {
        let entries = try GameJSON.prologueLevels.decode(
            [PrologueEntry].self,
            bundle: bundle
        )
        guard !entries.isEmpty else {
            throw DataError.invalid(GameJSON.prologueLevels.filename)
        }
        return try entries.map {
            try loadPrologue($0, campaign: campaign, bundle: bundle)
        }
    }

    private static func loadPrologue(
        _ entry: PrologueEntry,
        campaign: Campaign,
        bundle: Bundle
    ) throws -> Self {
        let tutorial =
            try entry.tutorial
            ?? GameJSON.tutorial.decode(TutorialData.self, bundle: bundle)
        guard tutorial.isValid(level: entry.level, enemies: campaign.enemies)
        else {
            throw DataError.invalid(entry.level.name)
        }
        return try validated(
            campaign: campaign,
            levels: [entry.level],
            resource: .prologueLevels,
            tutorial: tutorial
        )
    }

    private static func validated(
        campaign: Campaign,
        levels: [Level],
        resource: GameJSON,
        tutorial: TutorialData? = nil,
        story: StoryData? = nil
    ) throws -> Self {
        let allowed = Set(
            ["#", ".", "P", "O"]
                + (tutorial == nil ? campaign.enemies.map(\.tile) : [])
        )
        let bossesByTile = Dictionary(
            uniqueKeysWithValues: campaign.enemies.compactMap { enemy in
                enemy.bossName == nil ? nil : (enemy.tile, enemy)
            }
        )
        guard !levels.isEmpty else {
            throw DataError.invalid(resource.filename)
        }
        for (index, level) in levels.enumerated() {
            let cells = level.map.flatMap { $0.map(String.init) }
            let bosses = cells.compactMap { bossesByTile[$0] }
            guard let width = level.map.first?.count, (3...40).contains(width),
                (3...64).contains(level.map.count),
                level.map.allSatisfy({ $0.count == width }),
                (20...55).contains(level.wallHeight),
                [level.floor, level.wall, level.portal].allSatisfy(isHex),
                cells.allSatisfy(allowed.contains),
                cells.filter({ $0 == "P" }).count == 1,
                cells.filter({ $0 == "O" }).count == 1,
                bosses.count == (tutorial == nil ? 1 : 0),
                tutorial != nil || isConnected(cells: cells, width: width)
            else { throw DataError.invalid(level.name) }

            if let chapter = story?.chapter(for: index + 1) {
                guard let boss = bosses.first, chapter.bossID == boss.bossID,
                    level.storyCharacterID == boss.storyCharacterID
                else {
                    throw DataError.invalid("Story-Boss · \(level.name)")
                }
            }
        }
        return Self(
            campaign: campaign,
            levels: levels,
            tutorial: tutorial,
            story: story
        )
    }

    private static func isConnected(cells: [String], width: Int) -> Bool {
        guard let start = cells.firstIndex(of: "P") else { return false }
        var reached: Set<Int> = [start]
        var queue = [start]
        var index = 0
        while index < queue.count {
            let cell = queue[index]
            index += 1
            let column = cell % width
            var neighbors = [cell - width, cell + width]
            if column > 0 { neighbors.append(cell - 1) }
            if column + 1 < width { neighbors.append(cell + 1) }
            for next in neighbors
            where cells.indices.contains(next) && cells[next] != "#" {
                if reached.insert(next).inserted { queue.append(next) }
            }
        }
        return reached.count == cells.lazy.filter { $0 != "#" }.count
    }

    static func loadCampaign(bundle: Bundle = .main) throws -> Campaign {
        let characters = try GameJSON.characters.decode(
            Characters.self,
            bundle: bundle
        )
        let enemies = try GameJSON.enemies.decode([Enemy].self, bundle: bundle)
        let skins = try GameJSON.skins.decode([Skin].self, bundle: bundle)
        let campaign = Campaign(
            player: characters.player,
            enemies: enemies,
            recruits: characters.recruits,
            skins: skins,
            storyCast: characters.storyCast ?? []
        )
        guard
            Set(campaign.storyCast.map(\.id)).count == campaign.storyCast.count,
            campaign.storyCast.allSatisfy({ !$0.id.isEmpty && isHex($0.accent) }
            )
        else { throw DataError.invalid("Characters") }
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

        let storyIDs = campaign.enemies.compactMap(\.storyCharacterID)
        let castIDs = Set(campaign.storyCast.map(\.id))
        guard Set(tiles).count == tiles.count,
            Set(storyIDs).count == storyIDs.count,
            storyIDs.allSatisfy(castIDs.contains),
            campaign.enemies.allSatisfy({
                $0.tile.utf8.count == 1 && !reserved.contains($0.tile)
                    && ($0.storyCharacterID == nil
                        || ($0.bossName != nil && $0.bossProfile?.phases != nil))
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
