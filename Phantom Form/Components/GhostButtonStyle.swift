//
//  GhostButtonStyle.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import SwiftUI

struct GhostButtonStyle: ButtonStyle {

    enum Variant {
        case primary
        case secondary
        case energy
        case portal
    }

    var variant: Variant = .secondary
    var selected = false

    @Environment(\.isEnabled)
    private var isEnabled

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    private var accent: Color {
        switch variant {
        case .primary:
            return .ghostMint
        case .secondary:
            return selected ? .ghostMint : .ghostBorder
        case .energy:
            return .ghostCyan
        case .portal:
            return .ghostViolet
        }
    }

    private var foreground: Color {
        switch variant {
        case .primary:
            return .backgroundColor
        case .secondary:
            return selected ? .ghostMint : .titleColor
        case .energy, .portal:
            return accent
        }
    }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity, minHeight: 48)
            .padding(.horizontal, 12)
            .background {
                RoundedRectangle(cornerRadius: 12)
                    .fill(
                        variant == .primary
                            ? Color.ghostMint
                            : Color.ghostSurface
                    )
            }
            .overlay {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(
                        accent,
                        lineWidth: selected ? 2 : 1
                    )
            }
            .opacity(
                !isEnabled ? 0.4 : configuration.isPressed ? 0.7 : 1
            )
            .scaleEffect(
                configuration.isPressed && !reduceMotion
                    ? 0.97 : 1
            )
            .animation(
                reduceMotion ? nil : .easeOut(duration: 0.15),
                value: configuration.isPressed
            )
    }
}
