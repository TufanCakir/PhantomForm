//
//  ColorExtension.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import SwiftUI

extension Color {
    static let backgroundColor = Color(hex: "#000000FF")
    static let titleColor = Color(hex: "#F2F5FAFF")
    static let startColor = Color(hex: "#87FFC4FF")
    static let phantomBlue = Color(hex: "#22315CFF")

    init(hex: String) {
        let cleaned =
            hex
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")

        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)

        let red: Double
        let green: Double
        let blue: Double
        let alpha: Double

        switch cleaned.count {
        case 8:
            red = Double((value & 0xFF00_0000) >> 24) / 255.0
            green = Double((value & 0x00FF_0000) >> 16) / 255.0
            blue = Double((value & 0x0000_FF00) >> 8) / 255.0
            alpha = Double(value & 0x0000_00FF) / 255.0
        case 6:
            red = Double((value & 0xFF00_00) >> 16) / 255.0
            green = Double((value & 0x00FF_00) >> 8) / 255.0
            blue = Double(value & 0x0000_FF) / 255.0
            alpha = 1.0
        default:
            red = 0.0
            green = 0.0
            blue = 0.0
            alpha = 1.0
        }

        self.init(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }
}
