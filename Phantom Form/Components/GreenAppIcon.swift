//
//  GreenAppIcon.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import SwiftUI

struct AppIcon: View {
    var body: some View {
        ZStack {
            Color.black
                .ignoresSafeArea()

            HStack {
                Text("P")
                Text("F")
            }
            .foregroundStyle(Color.titleColor)
            .font(.system(size: 700))
            .italic()
        }
        .frame(width: 1024, height: 1024)
    }
}

#Preview {
    AppIcon()
        .scaleEffect(0.30)
}
