//
//  AppLanguage.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 14.12.26.
//

import Foundation
import SwiftUI

enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case english = "en"
    case german = "de"

    var id: String { rawValue }

    var locale: Locale {
        switch self {
        case .system: .autoupdatingCurrent
        case .english: Locale(identifier: "en")
        case .german: Locale(identifier: "de")
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .system: "System Language"
        case .english: "English"
        case .german: "German"
        }
    }

    var icon: String {
        switch self {
        case .system: "iphone"
        case .english, .german: "globe"
        }
    }
}
