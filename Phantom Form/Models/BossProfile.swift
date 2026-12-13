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

    static let standard = Self(range: 43, windup: 0.72, cooldown: 1.3)

    var isValid: Bool {
        range.isFinite && windup.isFinite && cooldown.isFinite
            && range > 0 && windup > 0 && cooldown > 0
    }
}
