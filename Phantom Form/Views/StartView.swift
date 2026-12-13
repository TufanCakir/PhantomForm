//
//  StartView.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import SwiftUI

struct StartView: View {

    let onStart: () -> Void

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    @State private var animate = false

    var body: some View {
        Button(action: onStart) {
            ZStack {
                Color.backgroundColor
                    .ignoresSafeArea()

                RadialGradient(
                    colors: [
                        .ghostWorldColor,
                        .backgroundColor,
                    ],
                    center: .center,
                    startRadius: 20,
                    endRadius: 340
                )
                .ignoresSafeArea()

                VStack(spacing: 60) {
                    ZStack {
                        portalRings

                        PhantomFormGreenTitle()
                    }

                    Text("PRESS TO START")
                        .font(.headline.weight(.bold))
                        .tracking(4)
                        .foregroundStyle(Color.ghostMint)
                        .opacity(animate ? 0.4 : 1)
                }
                .padding(24)
            }
            .frame(
                maxWidth: .infinity,
                maxHeight: .infinity
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Spiel starten")
        .onAppear {
            guard !reduceMotion else { return }

            withAnimation(
                .easeInOut(duration: 1.8)
                    .repeatForever(autoreverses: true)
            ) {
                animate = true
            }
        }
        .onDisappear {
            animate = false
        }
        .preferredColorScheme(.dark)
    }

    private var portalRings: some View {
        ZStack {
            ForEach(0..<4) { index in
                Circle()
                    .strokeBorder(
                        LinearGradient.ghostEnergy,
                        lineWidth: index == 1 ? 2 : 1
                    )
                    .frame(
                        width: 150 + CGFloat(index) * 32,
                        height: 150 + CGFloat(index) * 32
                    )
                    .opacity(0.6 - Double(index) * 0.13)
            }
        }
        .scaleEffect(animate ? 1.08 : 0.95)
        .accessibilityHidden(true)
    }
}

#Preview {
    StartView {}
}
