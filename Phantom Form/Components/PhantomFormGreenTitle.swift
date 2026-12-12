//
//  PhantomFormGreenTitle.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import SwiftUI

struct PhantomFormGreenTitle: View {

    var body: some View {
        VStack(spacing: -8) {
            Text("PHANTOM")
                .font(.system(size: 50))
                .tracking(5)
                .italic()
                .foregroundStyle(
                    LinearGradient(
                        colors: [
                            Color.neonGreen, Color.emeraldDark, Color.neonGreen,
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            Text("FORM")
                .font(.system(size: 50))
                .tracking(5)
                .italic()
                .foregroundStyle(
                    LinearGradient(
                        colors: [
                            Color.neonGreen, Color.emeraldDark, Color.neonGreen,
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        }
    }
}

#Preview {
    PhantomFormGreenTitle()
        .preferredColorScheme(.dark)
}
