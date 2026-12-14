//
//  PhantomFormGreenTitle.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import SwiftUI

struct PhantomFormGreenTitle: View {

    var size: CGFloat = 42

    var body: some View {
        VStack(spacing: -size * 0.1) {
            Text(verbatim: "PHANTOM")
                .foregroundStyle(Color.titleColor)

            Text(verbatim: "FORM")
                .tracking(size * 0.19)
                .foregroundStyle(LinearGradient.ghostEnergy)
        }
        .font(.system(size: size, weight: .black))
        .italic()
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Phantom Form")
        .accessibilityAddTraits(.isHeader)
    }
}

#Preview {
    VStack(spacing: 32) {
        PhantomFormGreenTitle(size: 24)
        PhantomFormGreenTitle(size: 42)
        PhantomFormGreenTitle(size: 56)
    }
    .padding()
    .background(Color.backgroundColor)
    .preferredColorScheme(.dark)
}

#Preview {
    PhantomFormGreenTitle()
        .padding()
        .background(Color.backgroundColor)
        .preferredColorScheme(.dark)
}
