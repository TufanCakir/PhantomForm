//
//  StartView.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import SwiftUI

struct StartView: View {
    let onStart: () -> Void

    @State private var animate = false

    var body: some View {
        Button(action: onStart) {
            VStack(spacing: 28) {
                Text("PHANTOM FORM")
                    .font(.largeTitle.weight(.black))
                    .foregroundStyle(Color.titleColor)

                Text("PRESS TO START")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(Color.phantomBlue)
                    .opacity(animate ? 0.35 : 1.0)
                    .scaleEffect(animate ? 0.96 : 1.0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.backgroundColor)
        }
        .buttonStyle(.plain)
        .onAppear {
            withAnimation(
                .easeInOut(duration: 1.0).repeatForever(autoreverses: true)
            ) {
                animate = true
            }
        }
    }
}

#Preview {
    StartView {}
}
