//
//  ContentView.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import SwiftUI

struct ContentView: View {

    var onExit: (() -> Void)? = nil

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    @State private var showExporter = false
    @State private var isGhost = false
    @State private var portalOpen = false
    @State private var catalog: AdventureData.Campaign?
    @State private var transformationStarted: Date?
    @State private var selectedID = "mika"

    private var formColor: Color {
        isGhost ? .phantomForm : .humanForm
    }

    private var isTransforming: Bool {
        transformationStarted != nil
    }

    private var styles: [String] {
        guard let catalog else { return ["mika"] }
        return catalog.fighters.map(\.id)
            + catalog.skins.map(\.id).filter { $0 != "classic" }
    }

    private var selectedFighter: AdventureData.Fighter? {
        catalog?.fighters.first { $0.id == selectedID }
    }

    private var selectedSkin: AdventureData.Skin? {
        catalog?.skins.first { $0.id == selectedID }
    }

    private var selectedName: String {
        selectedFighter?.player.name ?? selectedSkin?.name ?? "Mika"
    }

    private var styleIndex: Int {
        styles.firstIndex(of: selectedID) ?? 0
    }

    private func changeStyle(_ direction: Int) {
        guard !isTransforming, !styles.isEmpty else {
            return
        }

        let nextIndex =
            (styleIndex + direction + styles.count)
            % styles.count

        selectedID = styles[nextIndex]
    }

    private func styleArrow(direction: Int) -> some View {
        Button {
            changeStyle(direction)
        } label: {
            PhantomIcon(name: "back", size: 22)
                .rotationEffect(
                    .degrees(direction < 0 ? 0 : 180)
                )
                .foregroundStyle(Color.ghostMint)
                .frame(width: 48, height: 48)
                .background(
                    Color.ghostSurfaceElevated,
                    in: .rect(cornerRadius: 10)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(Color.ghostBorder)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            direction < 0
                ? "Previous Style"
                : "Next Style"
        )
    }

    // MARK: - Body

    var body: some View {

        VStack(spacing: 12) {

            topBar

            ScrollView {

                ViewThatFits(in: .horizontal) {

                    landscapeLayout

                    portraitLayout
                }
                .frame(maxWidth: 820)
                .padding(16)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
        }
        .background {
            background
        }
        .preferredColorScheme(.dark)
        .tint(.ghostMint)
        .fullScreenCover(isPresented: $showExporter) {
            NavigationStack {
                IconExporterView()
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Close", systemImage: "xmark") {
                                showExporter = false
                            }
                        }
                    }
            }
        }
        .task {
            catalog = try? AdventureData.loadCampaign()
        }
        .task(id: transformationStarted) {

            guard transformationStarted != nil else {
                return
            }

            do {
                try await Task.sleep(
                    for: .seconds(
                        GhostStage.transformationDuration
                    )
                )

                transformationStarted = nil

            } catch {
                return
            }
        }
    }

    // MARK: - Layouts

    private var portraitLayout: some View {
        VStack(spacing: 12) {
            header
            stylePicker
            stage
            formStatus
            actionButtons
        }
        .frame(maxWidth: 420)
    }

    private var landscapeLayout: some View {
        HStack(alignment: .center, spacing: 24) {
            stage
                .frame(width: 300)

            VStack(spacing: 16) {
                header
                stylePicker
                formStatus
                actionButtons
            }
            .frame(width: 300)
        }
    }

    // MARK: - Top Bar

    private var topBar: some View {
        HStack {
            if let onExit {
                iconButton(
                    "chevron.left",
                    label: "Back",
                    action: onExit
                )
            } else {
                Color.clear
                    .frame(width: 44, height: 44)
            }

            Spacer()

            Text("PHANTOM LAB")
                .font(.caption.weight(.black))
                .tracking(3)
                .foregroundStyle(Color.secondaryText)

            Spacer()

            iconButton(
                "square.and.arrow.up",
                label: "Export App Icon"
            ) {
                showExporter = true
            }
        }
        .padding(.horizontal, 16)
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: 4) {
            PhantomFormGreenTitle()

            Text(
                portalOpen
                    ? "BEYOND THE THRESHOLD"
                    : "THRESHOLD LAB"
            )
            .font(.caption2.weight(.semibold))
            .tracking(2)
            .foregroundStyle(
                portalOpen
                    ? Color.ghostViolet
                    : Color.secondaryText
            )
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Style Selector

    private var stylePicker: some View {
        VStack(spacing: 10) {
            Text("SELECT STYLE")
                .font(.caption2.weight(.black))
                .tracking(3)
                .foregroundStyle(Color.secondaryText)

            HStack(spacing: 12) {
                styleArrow(direction: -1)

                VStack(spacing: 4) {
                    Text(
                        selectedID == "mika"
                            ? "MIKA"
                            : selectedName.uppercased()
                    )
                    .font(.title3.weight(.black))
                    .tracking(2)
                    .foregroundStyle(Color.ghostMint)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)

                    Text(
                        selectedFighter != nil
                            ? "FIGHTER"
                            : "SKIN"
                    )
                    .font(.caption2.weight(.semibold))
                    .tracking(2)
                    .foregroundStyle(Color.secondaryText)

                    Text("\(styleIndex + 1) / \(styles.count)")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(Color.secondaryText)
                }
                .frame(maxWidth: .infinity)

                styleArrow(direction: 1)
            }

            HStack(spacing: 4) {
                ForEach(styles, id: \.self) { style in
                    Capsule()
                        .fill(
                            selectedID == style
                                ? Color.ghostMint
                                : Color.ghostBorder
                        )
                        .frame(height: 4)
                }
            }
            .accessibilityHidden(true)
        }
        .padding(12)
        .background(
            Color.ghostSurface,
            in: .rect(cornerRadius: 12)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Color.ghostBorder)
        }
        .disabled(isTransforming)
    }

    // MARK: - Stage

    private var stage: some View {
        GhostStage(
            isGhost: isGhost,
            portalOpen: portalOpen,
            transformationStarted: transformationStarted,
            style: selectedFighter?.style ?? selectedSkin?.style ?? .classic,
            hair: catalog?.recruits.first {
                $0.id == selectedID
            }?.player.resolvedHair
                ?? catalog?.player.resolvedHair
                ?? .standard
        )
        .aspectRatio(1, contentMode: .fit)
        .clipShape(.rect(cornerRadius: 16))
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(
                    formColor.opacity(0.5),
                    lineWidth: 1
                )
        }
        .accessibilityLabel(
            isGhost
                ? "\(selectedName) in Ghost Form"
                : "\(selectedName) in Human Form"
        )
    }

    // MARK: - Form Status

    private var formStatus: some View {

        HStack(spacing: 10) {

            Image(
                systemName: isGhost
                    ? "bolt.fill"
                    : "person.fill"
            )
            .font(.title3.weight(.bold))
            .foregroundStyle(formColor)
            .frame(width: 38, height: 38)
            .background(
                formColor.opacity(0.12),
                in: .rect(cornerRadius: 10)
            )

            VStack(alignment: .leading, spacing: 2) {

                Text(
                    selectedID == "mika"
                        ? "MIKA"
                        : selectedName.uppercased()
                )
                .font(.subheadline.weight(.black))
                .foregroundStyle(Color.titleColor)

                Text(isGhost ? "GHOST FORM" : "HUMAN FORM")
                    .font(.caption2.weight(.semibold))
                    .tracking(1)
                    .foregroundStyle(formColor)
            }

            Spacer()

            Circle()
                .fill(formColor)
                .frame(width: 7, height: 7)
                .accessibilityHidden(true)
        }
        .padding(12)
        .background(
            Color.ghostSurface,
            in: .rect(cornerRadius: 12)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Color.ghostBorder)
        }
    }

    // MARK: - Actions

    private var actionButtons: some View {

        HStack(spacing: 10) {

            Button(action: transform) {

                actionLabel(
                    isGhost ? "HUMAN" : "TRANSFORM",
                    icon: isGhost ? "human" : "transform"
                )
            }
            .buttonStyle(
                GhostButtonStyle(
                    variant: .energy,
                    selected: isGhost
                )
            )
            .disabled(isTransforming)

            Button {

                withAnimation(
                    reduceMotion ? nil : .easeInOut(duration: 0.25)
                ) {
                    portalOpen.toggle()
                }

            } label: {

                actionLabel(
                    portalOpen ? "CLOSE" : "PORTAL",
                    icon: "portal"
                )
            }
            .buttonStyle(
                GhostButtonStyle(
                    variant: .portal,
                    selected: portalOpen
                )
            )
        }
    }

    private func actionLabel(
        _ title: LocalizedStringKey,
        icon: String
    ) -> some View {
        HStack(spacing: 5) {
            PhantomIcon(name: icon, size: 26)

            Text(title)
                .font(.caption.weight(.black))
                .tracking(1)
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: 44)
    }

    // MARK: - Icon Button

    private func iconButton(
        _ icon: String,
        label: LocalizedStringKey,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Color.ghostMint)
                .frame(width: 44, height: 44)
                .background(
                    Color.ghostSurface,
                    in: .rect(cornerRadius: 12)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
    }

    // MARK: - Background

    private var background: some View {

        RadialGradient(
            colors: [
                portalOpen
                    ? Color.ghostViolet.opacity(0.18)
                    : Color.ghostWorldColor,

                Color.backgroundColor,
            ],
            center: .top,
            startRadius: 0,
            endRadius: 600
        )
        .ignoresSafeArea()
    }

    // MARK: - Transformation

    private func transform() {

        guard !isTransforming else { return }

        transformationStarted = reduceMotion ? nil : Date()

        isGhost.toggle()
    }
}

#Preview("Portrait") {
    ContentView()
}

#Preview("Landscape", traits: .landscapeLeft) {
    ContentView()
}
