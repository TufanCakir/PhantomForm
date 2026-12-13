//
//  ColorExtension.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import SwiftUI

extension Color {

    // MARK: - Main Theme

    nonisolated static let backgroundColor = Color(hex: "#080B12")
    nonisolated static let titleColor = Color(hex: "#F2F5FA")
    nonisolated static let startColor = Color(hex: "#87FFC4")
    nonisolated static let phantomBlue = Color(hex: "#22315C")

    // MARK: - Surfaces

    nonisolated static let ghostSurface = Color(hex: "#111925")
    nonisolated static let ghostSurfaceElevated = Color(hex: "#192538")
    nonisolated static let ghostBorder = Color(hex: "#2A3D55")

    // MARK: - Ghost Energy

    nonisolated static let ghostMint = Color(hex: "#87FFC4")
    nonisolated static let ghostCyan = Color(hex: "#00E5FF")
    nonisolated static let ghostGreen = Color(hex: "#00FF88")
    nonisolated static let ghostViolet = Color(hex: "#A78BFA")
    nonisolated static let ghostWhite = Color(hex: "#F2F5FA")

    // MARK: - Character Forms

    nonisolated static let humanForm = Color(hex: "#4D8DFF")
    nonisolated static let phantomForm = Color(hex: "#00E5FF")
    nonisolated static let transformation = Color(hex: "#D5FFF5")

    // MARK: - Gameplay

    nonisolated static let healthColor = Color(hex: "#FF5470")
    nonisolated static let energyColor = Color(hex: "#00E5FF")
    nonisolated static let enemyColor = Color(hex: "#A78BFA")
    nonisolated static let bossColor = Color(hex: "#FF416C")
    nonisolated static let shieldColor = Color(hex: "#4D8DFF")
    nonisolated static let rewardColor = Color(hex: "#FFD166")

    // MARK: - Text

    nonisolated static let primaryText = Color(hex: "#F2F5FA")
    nonisolated static let secondaryText = Color(hex: "#8494AB")
    nonisolated static let disabledText = Color(hex: "#475569")

    // MARK: - Environment

    nonisolated static let laboratoryColor = Color(hex: "#16313D")
    nonisolated static let crystalColor = Color(hex: "#6546A8")
    nonisolated static let fogColor = Color(hex: "#263B50")
    nonisolated static let ghostWorldColor = Color(hex: "#102C26")

    // MARK: - HEX Initializer

    nonisolated init(hex: String) {
        let cleaned =
            hex
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")

        guard
            [6, 8].contains(cleaned.count),
            let value = UInt64(cleaned, radix: 16)
        else {
            self = .black
            return
        }

        let red: Double
        let green: Double
        let blue: Double
        let alpha: Double

        switch cleaned.count {
        case 8:
            red = Double((value >> 24) & 0xFF) / 255
            green = Double((value >> 16) & 0xFF) / 255
            blue = Double((value >> 8) & 0xFF) / 255
            alpha = Double(value & 0xFF) / 255

        default:
            red = Double((value >> 16) & 0xFF) / 255
            green = Double((value >> 8) & 0xFF) / 255
            blue = Double(value & 0xFF) / 255
            alpha = 1
        }

        self.init(
            .sRGB,
            red: red,
            green: green,
            blue: blue,
            opacity: alpha
        )
    }
}

// MARK: - Ghost Gradients

extension LinearGradient {

    nonisolated static var ghostEnergy: LinearGradient {
        LinearGradient(
            colors: [.ghostMint, .ghostCyan],
            startPoint: .leading,
            endPoint: .trailing
        )
    }

    nonisolated static var phantomBackground: LinearGradient {
        LinearGradient(
            colors: [.backgroundColor, .phantomBlue],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    nonisolated static var ghostPortal: LinearGradient {
        LinearGradient(
            colors: [.ghostViolet, .ghostCyan, .ghostMint],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    nonisolated static var ghostTransformation: LinearGradient {
        LinearGradient(
            colors: [.ghostWhite, .ghostCyan, .ghostGreen],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}
