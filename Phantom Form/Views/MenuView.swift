//
//  MenuView.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import SwiftUI
import UIKit

struct MenuView: View {
    let music: GameMusic

    // MARK: - Pages

    private enum Page: String {
        case main = "Hauptmenü"
        case levels = "Levelauswahl"
        case settings = "Einstellungen"
        case shop = "Shop"
        case inventory = "Inventar"
        case skins = "Skins"
        case fighters = "Kämpfer"
        case game = "Spiel"
        case modes = "Spielmodus"
        case lab = "Labor"
        case music = "Musik"
    }

    // MARK: - Storage

    @AppStorage("preferLandscape")
    private var preferLandscape = false

    @AppStorage("auroraOwned")
    private var auroraOwned = false

    @AppStorage("mikaSkin")
    private var legacySkinID = "classic"

    @AppStorage("fighterInventory")
    private var storedInventory = Data()

    // MARK: - State

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    @State private var page: Page = .main
    @State private var levels: [AdventureData.Level] = []
    @State private var catalog: AdventureData.Campaign?
    @State private var selectedLevel = 0
    @State private var orientationError = false
    @State private var selectedMode: GameMode = .story
    @State private var isGhost = false
    @State private var portalOpen = false
    @State private var transformationStarted: Date?

    private var ownedFighters: [AdventureData.Fighter] {
        catalog?.fighters.filter {
            inventory.owned.contains($0.id)
        } ?? []
    }

    private var activeFighter: AdventureData.Fighter? {
        ownedFighters.first {
            $0.id == inventory.fighterID
        } ?? ownedFighters.first
    }

    private var activeStyle: FighterStyle {
        guard let fighter = activeFighter else {
            return .classic
        }

        if fighter.id == "mika" {
            return catalog?.skins.first {
                $0.id == inventory.skinID && inventory.owned.contains($0.id)
            }?.style ?? .classic
        }

        return fighter.style
    }

    private var isTransforming: Bool {
        transformationStarted != nil
    }

    private func changeFighter(_ direction: Int) {
        let fighters = ownedFighters

        guard !isTransforming,
            fighters.count > 1
        else {
            return
        }

        let index =
            fighters.firstIndex {
                $0.id == inventory.fighterID
            } ?? 0

        let next = (index + direction + fighters.count) % fighters.count

        updateInventory {
            $0.fighterID = fighters[next].id
        }
    }

    private func transformPreview() {
        guard !isTransforming else { return }

        transformationStarted = reduceMotion ? nil : Date()
        isGhost.toggle()
    }

    // MARK: - Body

    var body: some View {
        ZStack {
            LinearGradient.phantomBackground
                .ignoresSafeArea()

            if page == .game {
                let profile = inventory
                let fighterID =
                    profile.owned.contains(profile.fighterID)
                    ? profile.fighterID : "mika"
                let mode = selectedMode

                AdventureView(
                    mode: mode,
                    startingLevel: selectedLevel,
                    fighterID: fighterID,
                    skinID: profile.owned.contains(profile.skinID)
                        ? profile.skinID : "classic",
                    progress: profile.progress(for: fighterID),
                    onProgress: { event in
                        updateInventory { profile in
                            switch event {
                            case .defeatedEnemy(let isBoss):
                                profile.recordDefeat(
                                    fighterID: fighterID,
                                    isBoss: isBoss
                                )
                                if mode == .story, isBoss {
                                    profile.awardCredits(65)
                                }
                            case .leftLevel(let number):
                                if mode == .dungeon {
                                    profile.awardCredits(
                                        DifficultyScaling(level: number)
                                            .reward()
                                    )
                                }
                            }
                        }
                    }
                ) {
                    navigate(to: .main)
                }
                .transition(.opacity)
            } else if page == .lab {
                ContentView(onExit: {
                    navigate(to: .main)
                })
                .transition(.opacity)
            } else {
                menuScreen
                    .transition(.opacity)
            }
        }
        .tint(.ghostMint)
        .preferredColorScheme(.dark)
        .background {
            OrientationRequest(
                landscape: preferLandscape
            ) {
                orientationError = $0
            }
            .frame(width: 0, height: 0)
            .accessibilityHidden(true)
        }
        .task {
            if let data = try? AdventureData.load() {
                levels = data.levels
                catalog = data.campaign
            } else {
                catalog = try? AdventureData.loadCampaign()
            }
        }
    }

    private func fighterArrow(_ direction: Int) -> some View {
        Button {
            changeFighter(direction)
        } label: {
            PhantomIcon(name: "back", size: 24)
                .rotationEffect(
                    .degrees(direction < 0 ? 0 : 180)
                )
                .foregroundStyle(Color.ghostMint)
                .frame(width: 44, height: 44)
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
        .disabled(isTransforming || ownedFighters.count < 2)
        .accessibilityLabel(
            direction < 0
                ? "Vorheriger Kämpfer"
                : "Nächster Kämpfer"
        )
    }

    private func fighterStat(
        icon: String,
        value: String,
        title: String
    ) -> some View {
        HStack(spacing: 5) {
            PhantomIcon(name: icon, size: 16)
                .foregroundStyle(Color.ghostMint)

            Text(value)
                .font(.caption.monospacedDigit().bold())
                .foregroundStyle(Color.primaryText)

            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(Color.secondaryText)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(
            Color.ghostSurfaceElevated,
            in: .rect(cornerRadius: 8)
        )
    }

    // MARK: - Character Actions

    private var characterActions: some View {
        HStack(spacing: 8) {
            Button(action: transformPreview) {
                characterActionLabel(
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
                    reduceMotion
                        ? nil
                        : .easeInOut(duration: 0.25)
                ) {
                    portalOpen.toggle()
                }
            } label: {
                characterActionLabel(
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

    private func characterActionLabel(
        _ title: String,
        icon: String
    ) -> some View {
        HStack(spacing: 6) {
            PhantomIcon(name: icon, size: 22)

            Text(title)
                .font(.caption.weight(.black))
                .tracking(1)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: 32)
    }

    @ViewBuilder
    private var characterPreview: some View {
        if let fighter = activeFighter {
            let progress = inventory.progress(for: fighter.id)
            let player = progress.applying(to: fighter.player)

            VStack(spacing: 8) {
                GhostStage(
                    isGhost: isGhost,
                    portalOpen: portalOpen,
                    transformationStarted: transformationStarted,
                    style: activeStyle,
                    hair: player.resolvedHair
                )
                .aspectRatio(1, contentMode: .fit)
                .frame(
                    maxWidth: 340,
                    maxHeight: .infinity
                )
                .layoutPriority(-1)
                .clipShape(.rect(cornerRadius: 12))

                HStack(spacing: 12) {
                    fighterArrow(-1)

                    VStack(spacing: 4) {
                        Text(player.name.uppercased())
                            .font(.title2.weight(.black))
                            .tracking(3)
                            .foregroundStyle(Color.titleColor)

                        Text("LEVEL \(progress.advancement.level)")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Color.secondaryText)

                        Text(isGhost ? "GHOST FORM" : "HUMAN FORM")
                            .font(.caption2.weight(.black))
                            .tracking(2)
                            .foregroundStyle(
                                isGhost
                                    ? Color.phantomForm
                                    : Color.humanForm
                            )
                    }
                    .frame(maxWidth: .infinity)

                    fighterArrow(1)
                }

                HStack(spacing: 8) {
                    fighterStat(
                        icon: "health",
                        value: "\(player.health)",
                        title: "HP"
                    )

                    fighterStat(
                        icon: "flight",
                        value:
                            "\(Int(isGhost ? player.ghost.speed : player.human.speed))",
                        title: "SPEED"
                    )

                    fighterStat(
                        icon: "transform",
                        value: "\(player.ghostDuration.formatted())s",
                        title: "GHOST"
                    )
                }

                characterActions
            }
            .padding(12)
            .background {
                cardBackground()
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
            .onDisappear {
                transformationStarted = nil
            }
        }
    }

    // MARK: - Menu Screen

    private var menuScreen: some View {
        VStack(spacing: 0) {
            if page == .main {
                mainMenu
                    .frame(maxWidth: 620)
                    .padding(12)
                    .frame(
                        maxWidth: .infinity,
                        maxHeight: .infinity,
                        alignment: .top
                    )
            } else {
                pageHeader

                ScrollView {
                    pageContent
                        .id(page)
                        .transition(.opacity)
                        .frame(maxWidth: 620)
                        .padding(24)
                        .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
            }
        }
    }

    // MARK: - Page Content

    @ViewBuilder
    private var pageContent: some View {
        switch page {
        case .main:
            mainMenu

        case .levels:
            levelsPage

        case .settings:
            settingsPage

        case .music:
            MusicView(music: music)

        case .shop:
            shopPage

        case .inventory:
            inventoryPage

        case .skins:
            skinsPage

        case .fighters:
            rosterPage

        case .modes:
            modesPage

        case .lab:
            EmptyView()

        case .game:
            EmptyView()
        }
    }

    // MARK: - Page Header

    private var pageHeader: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                PhantomBackButton {
                    navigate(to: .main)
                }

                Text(page.rawValue.uppercased())
                    .font(.title2.weight(.black))
                    .foregroundStyle(Color.titleColor)

                Spacer()
            }

            Rectangle()
                .fill(LinearGradient.ghostEnergy)
                .frame(height: 1)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    // MARK: - Game Modes

    private var modesPage: some View {

        VStack(spacing: 16) {

            ForEach(GameMode.allCases) { mode in

                modeCard(mode)
            }
        }
    }

    // MARK: - Mode Card

    private func modeCard(
        _ mode: GameMode
    ) -> some View {

        let accent: Color =
            mode == .story
            ? .ghostMint
            : .ghostCyan

        return VStack(alignment: .leading, spacing: 16) {

            Image(systemName: mode.icon)
                .font(.system(size: 48, weight: .bold))
                .foregroundStyle(accent)
                .frame(maxWidth: .infinity)
                .frame(height: 110)
                .background(
                    Color.ghostSurfaceElevated,
                    in: .rect(cornerRadius: 12)
                )

            Text(mode.title)
                .font(.title2.weight(.black))
                .foregroundStyle(accent)

            Text(mode.subtitle)
                .font(.subheadline)
                .foregroundStyle(Color.secondaryText)

            if mode == .dungeon {

                HStack(spacing: 12) {

                    Label("5 Level", systemImage: "map")

                    Label("Zufällig", systemImage: "shuffle")

                    Label("Offline", systemImage: "wifi.slash")
                }
                .font(.caption)
                .foregroundStyle(Color.secondaryText)
            }

            Button {

                selectedMode = mode
                selectedLevel = 0

                navigate(to: .game)

            } label: {

                Label(
                    mode == .story
                        ? "SPIELEN"
                        : "DUNGEON STARTEN",
                    systemImage: "play.fill"
                )
            }
            .buttonStyle(
                GhostButtonStyle(
                    variant: mode == .story
                        ? .primary
                        : .energy
                )
            )
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            cardBackground()
        }
    }

    private var menuButtons: some View {
        HStack(spacing: 6) {
            compactMenuItem(.levels, icon: "map", title: "Level")
            compactMenuItem(.fighters, icon: "person.2", title: "Fighter")
            compactMenuItem(.skins, icon: "tshirt", title: "Skins")
            compactMenuItem(.shop, icon: "bag", title: "Shop")
            compactMenuItem(.inventory, icon: "archivebox", title: "Items")
            compactMenuItem(.lab, icon: "flask", title: "Lab")
            compactMenuItem(.music, icon: "music.note", title: "Music")
            compactMenuItem(.settings, icon: "gearshape", title: "Setup")
        }
    }

    private func compactMenuItem(
        _ item: Page,
        icon: String,
        title: String
    ) -> some View {
        Button {
            navigate(to: item)
        } label: {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Color.ghostMint)

                Text(title)
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(Color.secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 58)
            .background {
                cardBackground()
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.rawValue)
    }

    private var menuTopBar: some View {
        HStack {
            Text("MENU")
                .font(.caption.weight(.black))
                .tracking(3)
                .foregroundStyle(Color.secondaryText)

            Spacer()

            HStack(spacing: 6) {
                PhantomIcon(name: "credits", size: 20)

                Text("\(inventory.credits)")
                    .font(.subheadline.monospacedDigit().bold())
            }
            .foregroundStyle(Color.rewardColor)
        }
    }

    // MARK: - Main Menu

    private var mainMenu: some View {
        VStack(spacing: 12) {
            menuTopBar
            menuButtons
            characterPreview

            Button {
                navigate(to: .modes)
            } label: {
                HStack(spacing: 8) {
                    PhantomIcon(name: "play", size: 22)

                    Text("SPIELEN")
                        .font(.headline.weight(.black))
                        .tracking(2)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(
                GhostButtonStyle(variant: .primary)
            )
        }
    }

    // MARK: - Levels

    private var levelsPage: some View {
        let bosses = Set(
            (catalog?.enemies ?? []).compactMap { enemy in
                enemy.bossName == nil ? nil : enemy.tile.first
            }
        )

        return VStack(alignment: .leading, spacing: 12) {
            if levels.isEmpty {
                Text("Keine Level verfügbar")
                    .foregroundStyle(Color.secondaryText)
            } else {
                LevelMapPreview.legend
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            ForEach(levels.indices, id: \.self) { index in
                let level = levels[index]
                Button {

                    selectedMode = .story
                    selectedLevel = index

                    navigate(to: .game)
                } label: {
                    VStack(alignment: .leading, spacing: 12) {
                        LevelMapPreview(level: level, bossTiles: bosses)

                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Level \(index + 1)")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(Color.secondaryText)
                                Text(level.name)
                                    .font(.headline)
                                    .foregroundStyle(Color.titleColor)
                            }
                            Spacer(minLength: 4)
                            Image(systemName: "play.fill")
                                .foregroundStyle(Color.ghostMint)
                                .accessibilityHidden(true)
                        }
                    }
                    .padding(12)
                    .background { cardBackground() }
                }
                .buttonStyle(.plain)
                .accessibilityHint("Startet dieses Level")
            }
        }
    }

    // MARK: - Settings

    private var settingsPage: some View {
        VStack(alignment: .leading, spacing: 16) {

            sectionTitle(
                "Bildschirmformat",
                icon: "iphone"
            )

            LazyVGrid(
                columns: [
                    GridItem(.flexible()),
                    GridItem(.flexible()),
                ],
                spacing: 12
            ) {
                orientationButton(
                    title: "Hochformat",
                    icon: "iphone",
                    landscape: false
                )

                orientationButton(
                    title: "Querformat",
                    icon: "iphone.landscape",
                    landscape: true
                )
            }

            if orientationError {
                Label(
                    "Dieses Fenster lässt den Formatwechsel gerade nicht zu.",
                    systemImage: "exclamationmark.triangle"
                )
                .font(.caption)
                .foregroundStyle(Color.healthColor)
            }
        }
        .padding(16)
        .background {
            cardBackground()
        }
    }

    private var inventory: FighterInventory {
        (try? JSONDecoder().decode(FighterInventory.self, from: storedInventory))
            ?? FighterInventory(
                legacyAurora: auroraOwned,
                legacySkinID: legacySkinID
            )
    }

    private func updateInventory(_ update: (inout FighterInventory) -> Void) {
        var next = inventory
        update(&next)
        if let encoded = try? JSONEncoder().encode(next) {
            storedInventory = encoded
        }
    }

    private var shopPage: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label(
                "\(inventory.credits) Credits",
                systemImage: "circle.hexagongrid.fill"
            )
            .font(.title2.bold())
            .foregroundStyle(Color.ghostMint)
            Text(
                "Story-Bosse bringen 65 Credits. Im Dungeon erhältst du steigende Credits am Portal."
            )
            .font(.subheadline)
            .foregroundStyle(Color.secondaryText)

            if let catalog {
                sectionTitle("Kämpfer", icon: "person.2")
                ForEach(catalog.recruits) { fighter in
                    fighterCard(fighter, inShop: true)
                }
                sectionTitle("Mika-Skins", icon: "tshirt")
                    .padding(.top, 8)
                ForEach(catalog.skins.filter { $0.price > 0 }) { skin in
                    skinCard(skin, inShop: true)
                }
            } else {
                Text("Der Katalog konnte nicht geladen werden.")
            }
        }
    }

    private var inventoryPage: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label(
                "\(inventory.credits) Credits",
                systemImage: "circle.hexagongrid.fill"
            )
            .foregroundStyle(Color.ghostMint)
            if let catalog {
                sectionTitle("Deine Kämpfer", icon: "person.2")
                ForEach(
                    catalog.fighters.filter { inventory.owned.contains($0.id) }
                ) { fighter in
                    fighterCard(fighter, inShop: false)
                }
                sectionTitle("Deine Mika-Skins", icon: "tshirt")
                    .padding(.top, 8)
                ForEach(
                    catalog.skins.filter { inventory.owned.contains($0.id) }
                ) { skin in
                    skinCard(skin, inShop: false)
                }
            }
        }
    }

    private var rosterPage: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let catalog {
                ForEach(catalog.fighters) { fighter in
                    fighterCard(fighter, inShop: false)
                    if inventory.owned.contains(fighter.id) {
                        FighterProgressCard(
                            progress: inventory.progress(for: fighter.id)
                        ) { stat in
                            updateInventory {
                                $0.upgrade(fighterID: fighter.id, stat: stat)
                            }
                        }
                    }
                }
                Button("Zum Shop", systemImage: "bag") { navigate(to: .shop) }
                    .buttonStyle(GhostButtonStyle(variant: .secondary))
            }
        }
    }

    private var skinsPage: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Mika", icon: "person.crop.circle")
            if let catalog {
                ForEach(catalog.skins) { skin in
                    skinCard(skin, inShop: false)
                }
                Button("Zum Shop", systemImage: "bag") { navigate(to: .shop) }
                    .buttonStyle(GhostButtonStyle(variant: .secondary))
            }
        }
    }

    private func fighterCard(_ fighter: AdventureData.Fighter, inShop: Bool)
        -> some View
    {
        let player = inventory.progress(for: fighter.id).applying(
            to: fighter.player
        )
        return RosterCard(
            name: player.name,
            detail:
                "\(player.health) Leben · \(player.human.speed.formatted()) Tempo · \(player.ghost.damage) Geisterschaden · \(player.ghostDuration.formatted()) s Geist",
            style: fighter.id == "mika"
                ? catalog?.skins.first { $0.id == inventory.skinID }?.style
                    ?? .classic
                : fighter.style,
            hair: player.resolvedHair,
            action: cardAction(
                id: fighter.id,
                price: fighter.price,
                selection: inventory.fighterID,
                inShop: inShop
            ),
            perform: {
                updateInventory { profile in
                    if inShop {
                        _ = profile.purchase(
                            id: fighter.id,
                            price: fighter.price
                        )
                    } else if profile.owned.contains(fighter.id) {
                        profile.fighterID = fighter.id
                    }
                }
            }
        )
    }

    private func skinCard(_ skin: AdventureData.Skin, inShop: Bool) -> some View
    {
        RosterCard(
            name: skin.name,
            detail: "Outfit für Mika",
            style: skin.style,
            hair: catalog?.player.resolvedHair ?? .standard,
            action: cardAction(
                id: skin.id,
                price: skin.price,
                selection: inventory.skinID,
                inShop: inShop
            ),
            perform: {
                updateInventory { profile in
                    if inShop {
                        _ = profile.purchase(id: skin.id, price: skin.price)
                    } else if profile.owned.contains(skin.id) {
                        profile.skinID = skin.id
                    }
                }
            }
        )
    }

    private func cardAction(
        id: String,
        price: Int,
        selection: String,
        inShop: Bool
    ) -> RosterCard.Action {
        let owned = inventory.owned.contains(id)
        if inShop {
            if owned { return .init(title: "Im Inventar", enabled: false) }
            let title =
                inventory.credits >= price
                ? "Kaufen · \(price) Credits" : "\(price) Credits benötigt"
            return .init(title: title, enabled: inventory.credits >= price)
        }
        if !owned { return .init(title: "Im Shop erhältlich", enabled: false) }
        if id == selection { return .init(title: "Ausgewählt", enabled: false) }
        return .init(title: "Auswählen", enabled: true)
    }

    // MARK: - Orientation Button

    private func orientationButton(
        title: String,
        icon: String,
        landscape: Bool
    ) -> some View {

        let selected = preferLandscape == landscape

        return Button {
            preferLandscape = landscape
        } label: {
            VStack(spacing: 12) {

                Image(systemName: icon)
                    .font(.system(size: 32))

                Text(title)
                    .font(.subheadline.weight(.bold))

                Image(
                    systemName: selected
                        ? "checkmark.circle.fill"
                        : "circle"
                )
                .font(.caption)
            }
            .foregroundStyle(
                selected
                    ? Color.ghostMint
                    : Color.secondaryText
            )
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
            .background {
                cardBackground(selected: selected)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(
            selected ? .isSelected : []
        )
    }

    // MARK: - Menu Item

    private func menuItem(
        _ item: Page,
        icon: String
    ) -> some View {
        Button {
            navigate(to: item)
        } label: {
            HStack(spacing: 12) {

                Image(systemName: icon)
                    .foregroundStyle(Color.ghostMint)
                    .frame(width: 24)

                Text(item.rawValue)
                    .foregroundStyle(Color.titleColor)

                Spacer(minLength: 0)
            }
            .padding(.vertical, 6)
        }
        .buttonStyle(
            GhostButtonStyle(variant: .secondary)
        )
    }

    // MARK: - Section Title

    private func sectionTitle(
        _ title: String,
        icon: String
    ) -> some View {
        Label(title.uppercased(), systemImage: icon)
            .font(.headline.weight(.bold))
            .foregroundStyle(Color.ghostMint)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Card Background

    private func cardBackground(
        selected: Bool = false
    ) -> some View {
        RoundedRectangle(cornerRadius: 14)
            .fill(
                selected
                    ? Color.ghostSurfaceElevated
                    : Color.ghostSurface
            )
            .overlay {
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(
                        selected
                            ? Color.ghostCyan
                            : Color.ghostBorder,
                        lineWidth: selected ? 2 : 1
                    )
            }
    }

    // MARK: - Navigation

    private func navigate(to destination: Page) {
        withAnimation(
            reduceMotion
                ? nil
                : .easeInOut(duration: 0.25)
        ) {
            page = destination
        }
    }

}

private struct FighterProgressCard: View {
    let progress: FighterProgress
    let upgrade: (FighterUpgrade) -> Void

    var body: some View {
        let advancement = progress.advancement

        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Kämpferstufe \(advancement.level)").font(.headline)
                Spacer()
                Text("Punkte: \(progress.availablePoints)").foregroundStyle(
                    Color.ghostMint
                )
            }
            ProgressView(
                value: Double(advancement.xp),
                total: Double(advancement.required)
            )
            .tint(.ghostMint)
            .accessibilityLabel("Erfahrungspunkte")
            Text("\(advancement.xp) / \(advancement.required) XP")
                .font(.caption.monospacedDigit())
                .foregroundStyle(Color.secondaryText)

            ForEach(FighterUpgrade.allCases) { stat in
                let rank = progress.rank(stat)
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(title(stat)).font(.subheadline.weight(.semibold))
                        Text(effect(stat))
                            .font(.caption)
                            .foregroundStyle(Color.secondaryText)
                    }
                    Spacer()
                    Button {
                        upgrade(stat)
                    } label: {
                        Label(
                            "\(rank)/\(stat.maxRank)",
                            systemImage: "plus.circle.fill"
                        )
                    }
                    .buttonStyle(.bordered)
                    .disabled(
                        progress.availablePoints == 0 || rank >= stat.maxRank
                    )
                    .accessibilityLabel("Rang für \(title(stat)) erhöhen")
                    .accessibilityValue("\(rank) von \(stat.maxRank)")
                }
            }
        }
        .padding(14)
        .background(Color.ghostSurface, in: .rect(cornerRadius: 14))
    }

    private func title(_ stat: FighterUpgrade) -> String {
        switch stat {
        case .ghostMastery: "Ghost Mastery"
        case .power: "Power"
        case .vitality: "Vitality"
        }
    }

    private func effect(_ stat: FighterUpgrade) -> LocalizedStringKey {
        switch stat {
        case .ghostMastery: "+1 Sekunde Geisterform pro Rang"
        case .power: "+1 Angriffsschaden pro Rang"
        case .vitality: "+1 Lebenspunkt pro Rang"
        }
    }
}

private struct RosterCard: View {
    struct Action {
        let title: String
        let enabled: Bool
    }

    let name: String
    let detail: String
    let style: FighterStyle
    let hair: HairAppearance
    let action: Action
    let perform: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 0) {
                portrait(isGhost: false)
                portrait(isGhost: true)
            }
            .frame(maxWidth: .infinity)
            .background(Color.black.opacity(0.25), in: .rect(cornerRadius: 10))
            .accessibilityHidden(true)

            Text(name).font(.headline)
            Text(detail)
                .font(.subheadline)
                .foregroundStyle(Color.secondaryText)
            Button(action.title, action: perform)
                .buttonStyle(GhostButtonStyle(variant: .secondary))
                .disabled(!action.enabled)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.ghostSurface, in: .rect(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(Color.ghostBorder)
                .allowsHitTesting(false)
        }
    }

    private func portrait(isGhost: Bool) -> some View {
        MikaSpriteArtwork(
            isGhost: isGhost,
            heading: .front,
            walkFrame: nil,
            strike: nil,
            style: style,
            hair: hair
        )
        .scaleEffect(0.34)
        .frame(width: 98, height: 126)
    }
}

#Preview {
    MenuView(music: GameMusic())
}
