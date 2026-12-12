//
//  MikaSkin.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import SwiftUI
import UIKit

enum MikaSkin: String, CaseIterable, Identifiable {
    case classic, aurora

    var id: String { rawValue }
    var name: String { self == .classic ? "Mika Original" : "Polarlicht" }
    var icon: String { self == .classic ? "person.fill" : "sparkles" }
    var tint: UIColor {
        self == .classic
            ? .white : UIColor(red: 0.48, green: 0.85, blue: 1, alpha: 1)
    }
}

struct MenuView: View {
    private enum Page: String, Identifiable {
        case levels = "Levelauswahl"
        case settings = "Einstellungen"
        case shop = "Shop"
        case inventory = "Inventar"
        case skins = "Skins"

        var id: String { rawValue }
    }

    @AppStorage("preferLandscape") private var preferLandscape = false
    @AppStorage("auroraOwned") private var auroraOwned = false
    @AppStorage("mikaSkin") private var skin = MikaSkin.classic
    @State private var page: Page?
    @State private var levelNames: [String] = []
    @State private var selectedLevel = 0
    @State private var playing = false
    @State private var orientationError = false

    var body: some View {
        Group {
            if playing {
                AdventureView(startingLevel: selectedLevel, skin: skin) {
                    playing = false
                }
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        PhantomFormGreenTitle()
                            .frame(maxWidth: .infinity)

                        Button {
                            playing = true
                        } label: {
                            Label("Spielen", systemImage: "play.fill")
                                .font(.headline)
                                .frame(maxWidth: .infinity, minHeight: 48)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Color(red: 0.09, green: 0.42, blue: 0.30))

                        LazyVGrid(
                            columns: [
                                GridItem(.adaptive(minimum: 165), spacing: 10)
                            ],
                            spacing: 10
                        ) {
                            menuItem(.levels, icon: "map")
                            menuItem(.settings, icon: "gearshape")
                            menuItem(.shop, icon: "bag")
                            menuItem(.inventory, icon: "archivebox")
                            menuItem(.skins, icon: "tshirt")
                        }
                    }
                    .frame(maxWidth: 620)
                    .padding(24)
                    .frame(maxWidth: .infinity)
                }
                .sheet(item: $page) { item in
                    NavigationStack {
                        List {
                            switch item {
                            case .levels:
                                ForEach(levelNames.indices, id: \.self) {
                                    index in
                                    Button {
                                        selectedLevel = index
                                        page = nil
                                        playing = true
                                    } label: {
                                        Label(
                                            levelNames[index],
                                            systemImage: "map"
                                        )
                                    }
                                }
                                if levelNames.isEmpty {
                                    Text("Keine Level verfügbar")
                                }
                            case .settings:
                                Toggle("Querformat", isOn: $preferLandscape)
                                Text(
                                    preferLandscape
                                        ? "Querformat gewählt"
                                        : "Hochformat gewählt"
                                )
                                .foregroundStyle(.secondary)
                                if orientationError {
                                    Text(
                                        "Dieses Fenster lässt den Formatwechsel gerade nicht zu."
                                    )
                                    .foregroundStyle(.secondary)
                                }
                            case .shop:
                                Label(
                                    MikaSkin.aurora.name,
                                    systemImage: MikaSkin.aurora.icon
                                )
                                Button(
                                    auroraOwned
                                        ? "Bereits im Inventar"
                                        : "Kostenlos freischalten"
                                ) {
                                    auroraOwned = true
                                }
                                .disabled(auroraOwned)
                            case .inventory:
                                ForEach(MikaSkin.allCases.filter(owns)) {
                                    item in
                                    Label(item.name, systemImage: item.icon)
                                }
                            case .skins:
                                ForEach(MikaSkin.allCases) { item in
                                    Button {
                                        skin = item
                                    } label: {
                                        HStack {
                                            Label(
                                                item.name,
                                                systemImage: item.icon
                                            )
                                            Spacer()
                                            if item == skin {
                                                Image(systemName: "checkmark")
                                                    .accessibilityLabel(
                                                        "Ausgerüstet"
                                                    )
                                            } else if !owns(item) {
                                                Image(systemName: "lock")
                                                    .accessibilityLabel(
                                                        "Gesperrt"
                                                    )
                                            }
                                        }
                                    }
                                    .disabled(!owns(item))
                                }
                            }
                        }
                        .navigationTitle(item.rawValue)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("Schließen") { page = nil }
                            }
                        }
                    }
                }
            }
        }
        .background(
            Color(red: 0.035, green: 0.055, blue: 0.09).ignoresSafeArea()
        )
        .background {
            OrientationRequest(landscape: preferLandscape) {
                orientationError = $0
            }
            .frame(width: 0, height: 0)
            .accessibilityHidden(true)
        }
        .preferredColorScheme(.dark)
        .task {
            if let data = try? AdventureData.load() {
                levelNames = data.levels.map(\.name)
            }
        }
    }

    private func owns(_ item: MikaSkin) -> Bool {
        item == .classic || auroraOwned
    }

    private func menuItem(_ item: Page, icon: String) -> some View {
        Button {
            page = item
        } label: {
            Label(item.rawValue, systemImage: icon)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        }
        .buttonStyle(.bordered)
        .tint(.white)
    }
}

private struct OrientationRequest: UIViewRepresentable {
    let landscape: Bool
    let reportFailure: (Bool) -> Void

    func makeUIView(context: Context) -> SceneView {
        SceneView()
    }

    func updateUIView(_ uiView: SceneView, context: Context) {
        uiView.configure(landscape: landscape, reportFailure: reportFailure)
    }

    final class SceneView: UIView {
        private var landscape = false
        private var lastRequest: Bool?
        private weak var lastScene: UIWindowScene?
        private var reportFailure: ((Bool) -> Void)?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            applyOrientation()
        }

        func configure(landscape: Bool, reportFailure: @escaping (Bool) -> Void)
        {
            self.landscape = landscape
            self.reportFailure = reportFailure
            applyOrientation()
        }

        private func applyOrientation() {
            guard let scene = window?.windowScene, reportFailure != nil,
                lastScene !== scene || lastRequest != landscape
            else { return }
            lastScene = scene
            lastRequest = landscape
            let requested = landscape
            Task { @MainActor [weak self, weak scene] in
                guard let self, let scene, self.window?.windowScene === scene,
                    self.landscape == requested
                else { return }
                self.reportFailure?(false)
                scene.requestGeometryUpdate(
                    .iOS(
                        interfaceOrientations: requested
                            ? .landscape : .portrait
                    )
                ) { [weak self] _ in
                    guard let self, self.landscape == requested else { return }
                    self.reportFailure?(true)
                }
            }
        }
    }
}

#Preview {
    MenuView()
}
