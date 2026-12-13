//
//  PhantomFormGreenTitle.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import SwiftUI

struct PhantomFormGreenTitle: View {

    var body: some View {
        VStack(spacing: -4) {
            Text("PHANTOM")
                .foregroundStyle(Color.titleColor)

            Text("FORM")
                .tracking(8)
                .foregroundStyle(LinearGradient.ghostEnergy)
        }
        .font(.system(size: 42, weight: .black))
        .italic()
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Phantom Form")
    }
}

#Preview {
    PhantomFormGreenTitle()
        .padding()
        .background(Color.backgroundColor)
        .preferredColorScheme(.dark)
}
