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
            let side = min(geometry.size.width, geometry.size.height)
            let clampedScale = min(max(fontScale, 0.25), 0.78)
            let fontSize = side * clampedScale
            let spacing = side * letterSpacingRatio

            ZStack {
                backgroundColor

                HStack(spacing: spacing) {
                    Text("P")
                    Text("F")
                }
                .font(.system(size: fontSize, weight: .black))
                .italic()
                .foregroundStyle(textColor)
                .lineLimit(1)
                .minimumScaleFactor(0.2)
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
    }
}

#Preview {
    AppIcon()
        .frame(width: 300, height: 300)
        .clipShape(RoundedRectangle(cornerRadius: 66))
}
