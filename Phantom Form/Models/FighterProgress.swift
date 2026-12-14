//
//  FighterProgress.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import Foundation

nonisolated enum FighterUpgrade: String, Codable, CaseIterable, Identifiable {
    case ghostMastery, power, vitality

    var id: String { rawValue }

    var maxRank: Int {
        switch self {
        case .ghostMastery, .vitality: 3
        case .power: 1
        }
    }
}

nonisolated struct FighterProgress: Codable {
    private(set) var totalXP = 0
    private var ranks: [FighterUpgrade: Int] = [:]

    var advancement: (level: Int, xp: Int, required: Int) {
        var xp = totalXP
        var level = 1
        var required = 60
        while xp >= required {
            xp -= required
            level += 1
            required += 30
        }
        return (level, xp, required)
    }

    var availablePoints: Int {
        advancement.level - 1 - ranks.values.reduce(0, +)
    }

    func rank(_ upgrade: FighterUpgrade) -> Int { ranks[upgrade, default: 0] }

    mutating func recordDefeat(isBoss: Bool) {
        totalXP = min(999_999, totalXP + (isBoss ? 40 : 10))
    }

    mutating func spendPoint(on upgrade: FighterUpgrade) -> Bool {
        guard availablePoints > 0, rank(upgrade) < upgrade.maxRank else {
            return false
        }
        ranks[upgrade, default: 0] += 1
        return true
    }

    func applying(to player: AdventureData.Player) -> AdventureData.Player {
        func upgraded(_ form: AdventureData.Form) -> AdventureData.Form {
            AdventureData.Form(
                artwork: form.artwork,
                speed: form.speed,
                damage: form.damage + rank(.power),
                range: form.range,
                cooldown: form.cooldown
            )
        }

        return AdventureData.Player(
            name: player.name,
            surname: player.surname,
            health: player.health + rank(.vitality),
            human: upgraded(player.human),
            ghost: upgraded(player.ghost),
            ghostDuration: player.ghostDuration + Double(rank(.ghostMastery)),
            hair: player.hair
        )
    }
}
