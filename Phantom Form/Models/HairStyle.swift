//
//  HairStyle.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 13.12.26.
//

import Foundation

nonisolated enum HairStyle: String, Codable, CaseIterable, Identifiable,
    Sendable
{
    case spiky
    case braided
    case short
    case asymmetric
    case swept
    case wild
    case fierce
    case geometric

    var id: String { rawValue }
}

nonisolated struct HairAppearance: Codable, Sendable {
    let style: HairStyle
    let humanColor: String
    let ghostColor: String

    static let standard = HairAppearance(
        style: .spiky,
        humanColor: "1C243D",
        ghostColor: "F2F5FA"
    )
}
