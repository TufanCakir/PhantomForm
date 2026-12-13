//
//  Phantom_FormApp.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import SwiftUI

@main
struct Phantom_FormApp: App {

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var music = GameMusic()
    @State private var hasStarted = false

    var body: some Scene {
        WindowGroup {
            ZStack {
                if hasStarted {
                    MenuView(music: music)
                        .transition(.opacity)
                } else {
                    StartView {
                        withAnimation(
                            reduceMotion ? nil : .easeInOut(duration: 0.6)
                        ) {
                            hasStarted = true
                        }
                    }
                    .transition(.opacity)
                }
            }
            .background(Color.backgroundColor)
            .task {
                await music.prepare()
            }
            .onChange(of: scenePhase, initial: true) { _, phase in
                music.setActive(phase == .active)
            }
            .preferredColorScheme(.dark)
            .statusBarHidden(true)
            .persistentSystemOverlays(.hidden)
        }
    }
}
