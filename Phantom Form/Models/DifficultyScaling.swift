//
//  DifficultyScaling.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import Foundation

nonisolated struct DifficultyScaling {

    let level: Int

    private var step: Double {
        Double(max(0, min(level, 100) - 1))
    }

    // MARK: - Regular Enemies

    var enemyHealthMultiplier: Double {
        min(2.5, 1.0 + step * 0.06)
    }

    var enemySpeedMultiplier: Double {
        min(1.25, 1.0 + step * 0.015)
    }

    var enemyDamageBonus: Int {
        min(2, Int(step) / 10)
    }

    // MARK: - Bosses

    var bossHealthMultiplier: Double {
        min(3.0, 1.0 + step * 0.09)
    }

    var bossSpeedMultiplier: Double {
        min(1.20, 1.0 + step * 0.01)
    }

    var bossDamageBonus: Int {
        min(2, Int(step) / 10)
    }

    // MARK: - Scale Enemy

    func scale(
        _ enemy: AdventureData.Enemy
    ) -> AdventureData.Enemy {

        let isBoss = enemy.bossName != nil

        let healthMultiplier =
            isBoss
            ? bossHealthMultiplier
            : enemyHealthMultiplier

        let speedMultiplier =
            isBoss
            ? bossSpeedMultiplier
            : enemySpeedMultiplier

        let damageBonus =
            isBoss
            ? bossDamageBonus
            : enemyDamageBonus

        return AdventureData.Enemy(
            tile: enemy.tile,
            color: enemy.color,
            health: max(
                1,
                Int(
                    (Double(enemy.health) * healthMultiplier)
                        .rounded()
                )
            ),
            speed: enemy.speed * speedMultiplier,
            damage: enemy.damage + damageBonus,
            radius: enemy.radius,
            charge: enemy.charge,
            bossName: enemy.bossName,
            bossProfile: enemy.bossProfile,
            storyCharacterID: enemy.storyCharacterID
        )
    }

    // MARK: - Scale Reward

    func reward(base: Int = 65) -> Int {
        base + Int(step) * 10
    }
}
