//
//  IconLibrary.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import Foundation

nonisolated enum IconLibrary {

    static let icons: [String: IconData] =
        (try? GameJSON.icons.decode([String: IconData].self)) ?? [:]

    static func icon(_ name: String) -> IconData? {
        icons[name]
    }
}
