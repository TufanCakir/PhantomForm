//
//  IconLibrary.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import Foundation

nonisolated enum IconLibrary {

    static let icons: [String: IconData] = {

        guard
            let url = Bundle.main.url(
                forResource: "Icons",
                withExtension: "json"
            )
        else {

            print("Icons.json fehlt.")
            return [:]
        }

        do {

            let data = try Data(contentsOf: url)

            return try JSONDecoder().decode(
                [String: IconData].self,
                from: data
            )

        } catch {

            print("Icon Error: \(error)")
            return [:]
        }
    }()

    static func icon(_ name: String) -> IconData? {
        icons[name]
    }
}
