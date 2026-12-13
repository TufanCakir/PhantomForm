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

    var id: String { rawValue }

    var title: String {
        switch self {
        case .story: "STORY"
        case .dungeon: "PHANTOM DUNGEON"
        }
    }

    var subtitle: String {
        switch self {
        case .story:
            "Erlebe die Geschichte der Geisterwelt."
        case .dungeon:
            "Jedes Abenteuer ist einzigartig."
        }
    }

    var icon: String {
        switch self {
        case .story: "book.closed.fill"
        case .dungeon: "shuffle"
        }
    }
}
