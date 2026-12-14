//
//  GameMode.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import Foundation

nonisolated enum GameMode: String, CaseIterable, Identifiable, Codable {

    case story
    case dungeon
    case tutorial

    var id: String { rawValue }

    var title: String {
        switch self {
        case .story:
            String(localized: "STORY")

        case .dungeon:
            String(localized: "PHANTOM DUNGEON")

        case .tutorial:
            String(localized: "PROLOGUE")
        }
    }

    var subtitle: String {
        switch self {
        case .story:
            String(localized: "Experience the story of the ghost world.")

        case .dungeon:
            String(localized: "Every adventure is unique.")

        case .tutorial:
            String(
                localized:
                    "The Awakening. Experience Mika's first encounter with Anima."
            )
        }
    }

    var icon: String {
        switch self {
        case .story:
            "book.closed.fill"

        case .dungeon:
            "shuffle"

        case .tutorial:
            "sparkles"
        }
    }
}
