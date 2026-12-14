//
//  BossProfile.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import Foundation

nonisolated struct BossProfile: Decodable {
    let range: Double
    let windup: Double
    let cooldown: Double

    enum Pattern: String, Decodable {
        case pulse, ring, shadowStep, beam
    }

    struct Attack: Decodable {
        let pattern: Pattern
        let range: Double
        let windup: Double
        let cooldown: Double
        var width: Double? = nil

        var isValid: Bool {
            (20...220).contains(range) && (0.50...5).contains(windup)
                && (0.40...10).contains(cooldown)
                && (width.map { (8...60).contains($0) } ?? true)
                && (pattern != .ring || (width ?? 20) < range)
        }
    }

    struct Phase: Decodable {
        let atOrBelowHealth: Double
        let attacks: [Attack]
    }

    var phases: [Phase]? = nil

    static let standard = Self(range: 43, windup: 0.72, cooldown: 1.3)

    func phaseIndex(healthFraction: Double) -> Int {
        phases?.lastIndex { healthFraction <= $0.atOrBelowHealth } ?? 0
    }

    func attacks(healthFraction: Double) -> [Attack] {
        if let phases, !phases.isEmpty {
            return phases[phaseIndex(healthFraction: healthFraction)].attacks
        }
        return [
            Attack(
                pattern: .pulse,
                range: range,
                windup: windup,
                cooldown: cooldown
            )
        ]
    }

    var isValid: Bool {
        guard range.isFinite, windup.isFinite, cooldown.isFinite,
            range > 0, windup > 0, cooldown > 0
        else { return false }
        guard let phases else { return true }
        return phases.first?.atOrBelowHealth == 1
            && phases.allSatisfy {
                (0...1).contains($0.atOrBelowHealth) && !$0.attacks.isEmpty
                    && $0.attacks.allSatisfy(\.isValid)
            }
            && zip(phases, phases.dropFirst()).allSatisfy {
                $0.atOrBelowHealth > $1.atOrBelowHealth
            }
    }
}
