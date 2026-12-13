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
    @State private var music = GameMusic()

    var body: some Scene {
        WindowGroup {
            MenuView(music: music)
                .task { await music.prepare() }
                .onChange(of: scenePhase, initial: true) { _, phase in
                    music.setActive(phase == .active)
                }
        }
    }
}

