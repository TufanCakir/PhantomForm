//
//  StoryDialogueView.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 14.12.26.
//

import SwiftUI

struct StoryDialogueView: View {
    let line: StoryData.Dialogue
    let character: AdventureData.StoryCharacter?
    let mikaHair: HairAppearance
    let position: Int
    let count: Int
    let onContinue: () -> Void

    @Environment(\.verticalSizeClass) private var verticalSizeClass

    private var accent: Color {
        character.map { Color(hex: $0.accent) } ?? .ghostCyan
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                if let character {
                    StoryCharacterPortrait(
                        character: character,
                        mikaHair: mikaHair
                    )
                    .frame(width: 68, height: 56)
                    .background(
                        Color.ghostSurfaceElevated,
                        in: .rect(cornerRadius: 8)
                    )
                    .accessibilityHidden(true)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(character?.fullName ?? line.speaker)
                        .font(.headline)
                        .foregroundStyle(Color.primaryText)
                    if let character {
                        Text(character.title)
                            .font(.subheadline)
                            .foregroundStyle(accent)
                    }
                }
            }

            ViewThatFits(in: .vertical) {
                dialogueText.fixedSize(horizontal: false, vertical: true)
                ScrollView { dialogueText }
            }
            .frame(maxHeight: verticalSizeClass == .compact ? 92 : 170)

            HStack {
                Text("\(position) / \(count)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(Color.secondaryText)
                    .accessibilityLabel("Dialogue line \(position) of \(count)")

                Spacer()

                Button("Continue", systemImage: "chevron.right") {
                    onContinue()
                }
                .buttonStyle(GhostButtonStyle(variant: .primary))
                .frame(maxWidth: 150)
            }
        }
        .padding(16)
        .frame(maxWidth: 540)
        .background(Color.ghostSurface, in: .rect(cornerRadius: 16))
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(Color.ghostBorder)
                .allowsHitTesting(false)
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    private var dialogueText: some View {
        Text(line.text)
            .font(.body)
            .foregroundStyle(Color.primaryText)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
