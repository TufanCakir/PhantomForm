//
//  TutorialData.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 14.12.26.
//

import Foundation

nonisolated struct TutorialData: Decodable {
    enum Step: String, CaseIterable, Decodable, Sendable {
        case movement, combat, awakening, energy, transformation, flight
        case invisibility, wall, ghostAttack, returnToHuman, portal

        var number: Int { (Self.allCases.firstIndex(of: self) ?? 0) + 1 }

        func hasReached(_ step: Self) -> Bool { number >= step.number }
    }

    struct Point: Decodable, Equatable, Sendable {
        let column: Int
        let row: Int
    }

    struct Spawn: Decodable, Equatable, Sendable {
        let column: Int
        let row: Int
        let tile: String
    }

    struct Dialogue: Decodable, Equatable, Sendable {
        let speaker: String
        let text: String
    }

    struct Lesson: Decodable, Equatable, Sendable {
        let step: Step
        let title: String
        let hint: String
        let target: Point?
        let spawns: [Spawn]?
        let dialogue: [Dialogue]
    }

    let lessons: [Lesson]

    func isValid(level: AdventureData.Level, enemies: [AdventureData.Enemy])
        -> Bool
    {
        guard lessons.map(\.step) == Step.allCases else { return false }
        let rows = level.map.map(Array.init)
        let regularEnemies = Set(
            enemies.filter { $0.bossName == nil }.map(\.tile)
        )
        func isFloor(column: Int, row: Int) -> Bool {
            rows.indices.contains(row) && rows[row].indices.contains(column)
                && rows[row][column] == "."
        }
        let requiresMarker: Set<Step> = [
            .movement, .awakening, .invisibility, .wall,
        ]
        let requiresEnemies: Set<Step> = [
            .combat, .energy, .invisibility, .ghostAttack,
        ]
        return lessons.allSatisfy { lesson in
            if let point = lesson.target {
                guard isFloor(column: point.column, row: point.row) else {
                    return false
                }
            } else if requiresMarker.contains(lesson.step) {
                return false
            }

            let spawns = lesson.spawns ?? []
            if requiresEnemies.contains(lesson.step), spawns.isEmpty {
                return false
            }
            return spawns.allSatisfy {
                isFloor(column: $0.column, row: $0.row)
                    && regularEnemies.contains($0.tile)
            }
        }
    }
}
