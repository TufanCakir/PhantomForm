//
//  PhantomBackButton.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 13.12.26.
//

import SwiftUI

struct PhantomBackButton: View {

    let action: () -> Void

    var body: some View {
        Button(action: action) {
            PhantomIcon(name: "back", size: 22)
                .foregroundStyle(Color.ghostMint)
                .frame(width: 44, height: 44)
                .background(
                    Color.ghostSurface.opacity(0.95),
                    in: .rect(cornerRadius: 10)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(Color.ghostBorder)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Zurück zum Hauptmenü")
    }
}
