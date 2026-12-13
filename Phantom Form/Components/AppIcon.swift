//
//  AppIcon.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import SwiftUI

struct AppIcon: View {

    var backgroundColor: Color = .backgroundColor
    var textColor: Color = .titleColor
    var fontScale: CGFloat = 0.52
    var letterSpacingRatio: CGFloat = 0.02

    var body: some View {
        GeometryReader { geometry in
            let side = min(
                geometry.size.width,
                geometry.size.height
            )

            let clampedScale = min(
                max(fontScale, 0.25),
                0.78
            )

            ZStack {
                backgroundColor

                Circle()
                    .trim(from: 0.04, to: 0.43)
                    .stroke(
                        LinearGradient.ghostEnergy,
                        style: StrokeStyle(
                            lineWidth: side * 0.025,
                            lineCap: .round
                        )
                    )
                    .rotationEffect(.degrees(-45))
                    .frame(
                        width: side * 0.74,
                        height: side * 0.74
                    )

                Circle()
                    .trim(from: 0.54, to: 0.93)
                    .stroke(
                        LinearGradient.ghostEnergy,
                        style: StrokeStyle(
                            lineWidth: side * 0.025,
                            lineCap: .round
                        )
                    )
                    .rotationEffect(.degrees(-45))
                    .frame(
                        width: side * 0.74,
                        height: side * 0.74
                    )

                HStack(spacing: side * letterSpacingRatio) {
                    Text("P")
                    Text("F")
                }
                .font(
                    .system(
                        size: side * clampedScale,
                        weight: .black
                    )
                )
                .italic()
                .foregroundStyle(textColor)
                .lineLimit(1)
                .minimumScaleFactor(0.2)
                .padding(side * 0.12)
            }
            .frame(
                width: geometry.size.width,
                height: geometry.size.height
            )
        }
    }
}

#Preview {
    AppIcon()
        .frame(width: 300, height: 300)
        .clipShape(
            RoundedRectangle(cornerRadius: 66)
        )
}
