//
//  ContentView.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import SwiftUI

struct ContentView: View {

    enum ActionButton: Hashable {
        case transform
        case portal
    }

    var onExit: (() -> Void)? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showExporter = false
    @State private var isGhost = false
    @State private var portalOpen = false
    @State private var transformationStarted: Date?
    @State private var armedButton: ActionButton?

    private let idleTextColor = Color(red: 0.95, green: 0.96, blue: 0.98)
    private let armedTextColor = Color(red: 0.53, green: 1.0, blue: 0.77)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    VStack(alignment: .leading, spacing: 10) {
                        PhantomFormGreenTitle()
                        Text(
                            portalOpen
                                ? "Jenseits der Schwelle" : "Das Schwellenlabor"
                        )
                        .foregroundStyle(Color.titleColor)
                    }

                    GhostStage(
                        isGhost: isGhost,
                        portalOpen: portalOpen,
                        transformationStarted: transformationStarted
                    )
                    .aspectRatio(4 / 5, contentMode: .fit)
                    .accessibilityLabel(
                        isGhost
                            ? "Mika in Geisterform"
                            : "Mika in seiner Alltagsform"
                    )
                    .task(id: transformationStarted) {
                        guard transformationStarted != nil else { return }
                        do {
                            try await Task.sleep(
                                for: .seconds(GhostStage.transformationDuration)
                            )
                            transformationStarted = nil
                        } catch {
                            return
                        }
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        Text(
                            isGhost
                                ? "Mika · Geisterform" : "Mika · Alltagsform"
                        )
                        .font(.headline)

                        Button {
                            handleTap(on: .transform)
                        } label: {
                            Text(
                                isGhost
                                    ? "Zurückverwandeln"
                                    : "Geisterkraft entfesseln",
                            )
                            .foregroundStyle(
                                armedButton == .transform
                                    ? armedTextColor : idleTextColor
                            )
                            .frame(maxWidth: .infinity, minHeight: 44)
                        }

                        Button {
                            handleTap(on: .portal)
                        } label: {
                            Text(
                                portalOpen
                                    ? "Geisterportal schließen"
                                    : "Geisterportal öffnen",

                            )
                            .foregroundStyle(
                                armedButton == .portal
                                    ? armedTextColor : idleTextColor
                            )
                            .frame(maxWidth: .infinity, minHeight: 44)
                        }
                    }
                    .animation(.easeInOut(duration: 0.2), value: armedButton)
                    .task(id: armedButton) {
                        guard armedButton != nil else { return }
                        do {
                            try await Task.sleep(for: .seconds(3))
                            armedButton = nil
                        } catch {
                            return
                        }
                    }
                }
                .frame(maxWidth: 480)
                .padding(20)
                .frame(maxWidth: .infinity)
                .padding(.bottom, 12)
            }
            .background(
                Color(red: 0.035, green: 0.055, blue: 0.09).ignoresSafeArea()
            )
            .tint(Color(red: 0.59, green: 1, blue: 0.77))
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button(
                        "App-Icon exportieren",
                        systemImage: "square.and.arrow.up"
                    ) {
                        showExporter = true
                    }
                }
                if let onExit {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(
                            "Start",
                            systemImage: "chevron.left",
                            action: onExit
                        )
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showExporter) {
            IconExporterView()
        }
    }

    private func handleTap(on button: ActionButton) {
        if armedButton == button {
            armedButton = nil
            switch button {
            case .transform:
                transform()
            case .portal:
                portalOpen.toggle()
            }
        } else {
            armedButton = button
        }
    }

    private func transform() {
        let now = Date()
        if let transformationStarted,
            now.timeIntervalSince(transformationStarted)
                < GhostStage.transformationDuration
        {
            return
        }

        transformationStarted = reduceMotion ? nil : now
        isGhost.toggle()
    }
}

#Preview {
    ContentView()
}
