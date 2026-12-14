//
//  StoryData.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import Foundation

nonisolated enum GameJSON: String {
    case characters = "Characters"
    case enemies = "Enemies"
    case skins = "Skins"
    case story = "Story"
    case tutorial = "Tutorial"
    case storyLevels = "story_levels"
    case dungeonLevels = "dungeon_levels"
    case prologueLevels = "prolog_levels"
    case icons = "Icons"
    case effects = "Effects"
    case music = "musik"

    var filename: String { rawValue + ".json" }

    func decode<Value: Decodable>(_ type: Value.Type, bundle: Bundle = .main)
        throws -> Value
    {
        guard let url = bundle.url(forResource: rawValue, withExtension: "json")
        else {
            throw ResourceError.missing(filename)
        }
        do {
            return try JSONDecoder().decode(type, from: Data(contentsOf: url))
        } catch {
            throw ResourceError.invalid(filename)
        }
    }

    private enum ResourceError: LocalizedError {
        case missing(String), invalid(String)

        var errorDescription: String? {
            switch self {
            case .missing(let filename): "Die Datei \(filename) fehlt."
            case .invalid(let filename):
                "Die Datei \(filename) konnte nicht gelesen werden."
            }
        }
    }
}
