//
//  PhantomFormGreenTitle.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import SwiftUI

struct PhantomFormGreenTitle: View {
    var body: some View {
        Text("PHANTOM FORM")
            .font(.largeTitle.bold())
            .foregroundStyle(Color.titleColor)
    }
}

#Preview {
    PhantomFormGreenTitle()
        .preferredColorScheme(.dark)
}
