//
//  Phantom_FormApp.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import SwiftUI

@main
struct Phantom_FormApp: App {

    @State private var hasStarted = false

    var body: some Scene {
        WindowGroup {
            ZStack {
                if hasStarted {
                    AdventureView {
                        withAnimation(.easeInOut(duration: 0.3)) {
                            hasStarted = false
                        }
                    }
                    .transition(
                        .opacity.combined(with: .scale(scale: 1.03))
                    )
                } else {
                    StartView {
                        withAnimation(.easeInOut(duration: 0.45)) {
                            hasStarted = true
                        }
                    }
                    .transition(.opacity)
                }
            }
            .background(Color.backgroundColor.ignoresSafeArea())
        }
    }
}
