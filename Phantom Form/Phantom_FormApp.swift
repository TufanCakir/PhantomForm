//
//  Phantom_FormApp.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import SwiftUI

@main
struct Phantom_FormApp: App {

    private enum AppScreen {
        case start
        case tutorial
        case menu
    }

    @Environment(\.scenePhase)
    private var scenePhase

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    @State private var music = GameMusic()
    @State private var screen: AppScreen = .start

    @AppStorage("appLanguage")
    private var appLanguage: AppLanguage = .system

    @AppStorage("hasCompletedTutorial")
    private var hasCompletedTutorial = false

    var body: some Scene {
        WindowGroup {
            ZStack {
                switch screen {
                case .start:
                    StartView {
                        navigate(
                            to: hasCompletedTutorial
                                ? .menu
                                : .tutorial
                        )
                    }
                    .transition(.opacity)

                case .tutorial:
                    AdventureView(
                        mode: .tutorial,
                        onTutorialFinished: {
                            hasCompletedTutorial = true
                            navigate(to: .menu)
                        },
                        onExit: {
                            navigate(to: .start)
                        }
                    )
                    .transition(.opacity)

                case .menu:
                    MenuView(music: music)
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
            .environment(\.locale, appLanguage.locale)
            .preferredColorScheme(.dark)
            .statusBarHidden(true)
            .persistentSystemOverlays(.hidden)
        }
    }

    // MARK: - Navigation

    private func navigate(to destination: AppScreen) {
        withAnimation(
            reduceMotion ? nil : .easeInOut(duration: 0.6)
        ) {
            screen = destination
        }
    }
}
