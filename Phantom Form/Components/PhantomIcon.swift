//
//  PhantomIcon.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import SwiftUI

struct PhantomIcon: View {

    let name: String

    var size: CGFloat = 24
    var lineWidth: CGFloat = 2

    var body: some View {

        Canvas { context, canvasSize in

            guard let icon = IconLibrary.icon(name)
            else {

                context.stroke(
                    Path(
                        CGRect(
                            x: 2,
                            y: 2,
                            width: canvasSize.width - 4,
                            height: canvasSize.height - 4
                        )
                    ),
                    with: .foreground,
                    lineWidth: 1
                )

                return
            }

            let scale =
                min(
                    canvasSize.width,
                    canvasSize.height
                ) / 32

            var path = Path()

            for segment in icon.paths {

                let points = segment.points.compactMap {
                    values -> CGPoint? in

                    guard values.count == 2 else {
                        return nil
                    }

                    return CGPoint(
                        x: CGFloat(values[0]) * scale,
                        y: CGFloat(values[1]) * scale
                    )
                }

                guard let first = points.first else {
                    continue
                }

                path.move(to: first)

                for point in points.dropFirst() {
                    path.addLine(to: point)
                }

                if segment.closed {
                    path.closeSubpath()
                }
            }

            if icon.filled {

                context.fill(
                    path,
                    with: .foreground
                )

            } else {

                context.stroke(
                    path,
                    with: .foreground,
                    style: StrokeStyle(
                        lineWidth: lineWidth * scale,
                        lineCap: .square,
                        lineJoin: .miter
                    )
                )
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

#Preview {

    HStack(spacing: 20) {

        PhantomIcon(name: "ghost", size: 48)
            .foregroundStyle(Color.ghostMint)

        PhantomIcon(name: "transform", size: 48)
            .foregroundStyle(Color.ghostCyan)

        PhantomIcon(name: "portal", size: 48)
            .foregroundStyle(Color.ghostViolet)
    }
    .padding()
    .background(Color.backgroundColor)
}
