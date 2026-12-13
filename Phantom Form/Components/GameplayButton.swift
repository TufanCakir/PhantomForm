//
//  GameplayButton.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import SwiftUI

struct GameplayButton: View {

    let icon: String
    let label: String

    var accent: Color = .ghostMint
    var size: CGFloat = 56
    var active = false

    let action: () -> Void

    var body: some View {
        Button(action: action) {
            PhantomIcon(
                name: icon,
                size: size * 0.42
            )
            .foregroundStyle(
                active ? Color.backgroundColor : accent
            )
            .frame(width: size, height: size)
            .background {
                Circle()
                    .fill(
                        active
                            ? accent
                            : Color.ghostSurface.opacity(0.95)
                    )
            }
            .overlay {
                Circle()
                    .strokeBorder(accent, lineWidth: 1.5)
            }
            .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}
