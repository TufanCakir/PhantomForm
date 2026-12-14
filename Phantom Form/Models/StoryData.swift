//
//  StoryData.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 14.12.26.
//

import Foundation

nonisolated struct StoryData: Decodable, Sendable {

    let levels: [Chapter]

    struct Chapter: Decodable, Sendable {
        let level: Int
        let bossID: String
        let intro: [Dialogue]
        let beforeBoss: [Dialogue]
        let afterBoss: [Dialogue]
    }

    struct Dialogue: Decodable, Equatable, Sendable {
        let speaker: String
        let text: String
    }

    func isValid(levelCount: Int, cast: [AdventureData.StoryCharacter]) -> Bool
    {
        let speakers = Set(cast.map(\.id))
        guard levelCount > 0, levels.count == levelCount,
            Set(levels.map(\.level)) == Set(1...levelCount)
        else { return false }

        return levels.allSatisfy { chapter in
            !chapter.bossID.isEmpty
                && [chapter.intro, chapter.beforeBoss, chapter.afterBoss]
                    .allSatisfy { dialogue in
                        !dialogue.isEmpty
                            && dialogue.allSatisfy {
                                speakers.contains($0.speaker)
                                    && !$0.text.trimmingCharacters(
                                        in: .whitespacesAndNewlines
                                    ).isEmpty
                            }
                    }
        }
    }

    func chapter(for level: Int) -> Chapter? {
        levels.first { $0.level == level }
    }
}
