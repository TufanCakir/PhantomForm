//
//  GreenAppIcon.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import SwiftUI

struct GreenAppIcon: View {
    var body: some View {
        ZStack {
            Color.black
                .ignoresSafeArea()

            HStack {
                Text("P")
                    .foregroundStyle(
                        LinearGradient(
                            colors: [
                                Color.neonGreen, Color.emeraldDark,
                                Color.neonGreen,
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                Text("F")
                    .foregroundStyle(
                        LinearGradient(
                            colors: [
                                Color.neonGreen, Color.emeraldDark,
                                Color.neonGreen,
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            }
            .font(.system(size: 700))
            .italic()
        }
        .frame(width: 1024, height: 1024)
    }
}

#Preview {
    GreenAppIcon()
}
