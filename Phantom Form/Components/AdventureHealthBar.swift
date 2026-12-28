//
//  AdventureHealthBar.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 28.12.26.
//

import SwiftUI

struct AdventureHealthBar: View {

    let value: Int
    let maximum: Int

    var accent: Color = .healthColor
    var height: CGFloat = 8

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    private var progress: CGFloat {
        guard maximum > 0 else { return 0 }

        return min(
            max(CGFloat(value) / CGFloat(maximum), 0),
            1
        )
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 3)
                    .fill(Color.ghostBorder)

                RoundedRectangle(cornerRadius: 3)
                    .fill(
                        LinearGradient(
                            colors: [
                                accent.opacity(0.75),
                                accent,
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(
                        width: geometry.size.width * progress
                    )
            }
        }
        .frame(height: height)
        .animation(
            reduceMotion ? nil : .easeOut(duration: 0.22),
            value: progress
        )
        .accessibilityElement(children: .ignore)
        .accessibilityValue("\(value) / \(maximum)")
    }
}

#Preview {
    VStack(spacing: 20) {
        AdventureHealthBar(value: 100, maximum: 100)
        AdventureHealthBar(value: 65, maximum: 100)
        AdventureHealthBar(value: 15, maximum: 100)
        AdventureHealthBar(value: 0, maximum: 100)

        AdventureHealthBar(
            value: 450,
            maximum: 1000,
            accent: .bossColor
        )
    }
    .padding()
    .background(Color.backgroundColor)
}
