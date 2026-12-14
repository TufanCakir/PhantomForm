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

    private enum Page {
        case main, levels, settings, shop
        case inventory, skins, fighters, storyCast
        case game, modes, lab, music

        var title: LocalizedStringKey {
            switch self {
            case .main: "Main Menu"
            case .levels: "Level Selection"
            case .settings: "Settings"
            case .shop: "Shop"
            case .inventory: "Inventory"
            case .skins: "Skins"
            case .fighters: "Fighters"
            case .storyCast: "Main Characters"
            case .game: "Game"
            case .modes: "Game Mode"
            case .lab: "Lab"
            case .music: "Music"
            }
        }
    }

    // MARK: - Storage

    @Binding var preferLandscape: Bool
    var orientationError = false

    @AppStorage("appLanguage")
    private var appLanguage: AppLanguage = .system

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
    @State private var dungeonPreview: AdventureData?
    @State private var dungeonLevels: AdventureData?
    @State private var prologues: [AdventureData] = []
    @State private var levelSelectionMode: GameMode = .story
    @State private var selectedAdventure: AdventureData?
    @State private var levelsReturnPage: Page = .main
    @State private var gameReturnPage: Page = .main
    @AppStorage("prologueSeen") private var prologueSeen = false
    @State private var tutorialReturnsToStory = false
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
                let mode = selectedMode
                let fighterID =
                    mode != .tutorial
                        && profile.owned.contains(profile.fighterID)
                    ? profile.fighterID : "mika"

                AdventureView(
                    mode: mode,
                    startingLevel: selectedLevel,
                    preparedAdventure: selectedAdventure
                        ?? (mode == .dungeon ? dungeonPreview : nil),
                    rerollDungeonOnRestart: mode == .dungeon
                        && selectedAdventure == nil,
                    fighterID: fighterID,
                    skinID: mode != .tutorial
                        && profile.owned.contains(profile.skinID)
                        ? profile.skinID : "classic",
                    progress: mode == .tutorial
                        ? FighterProgress() : profile.progress(for: fighterID),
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
                    },
                    onTutorialFinished: { finishPrologue() }
                ) {
                    navigate(to: gameReturnPage)
                }
                .id(mode)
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
        .task {
            let loaded = await Task.detached {
                let campaign = try? AdventureData.loadCampaign()
                let story = campaign.flatMap {
                    try? AdventureData.load(mode: .story, campaign: $0)
                }
                let dungeons = campaign.flatMap {
                    try? AdventureData.loadDungeonLevels(campaign: $0)
                }
                let tutorial =
                    campaign.flatMap {
                        try? AdventureData.loadPrologues(campaign: $0)
                    } ?? []
                return (campaign, story?.levels ?? [], dungeons, tutorial)
            }.value
            guard !Task.isCancelled else { return }
            catalog = loaded.0
            levels = loaded.1
            dungeonLevels = loaded.2
            prologues = loaded.3
        }
        .task(id: page == .levels && levelSelectionMode == .dungeon) {
            guard page == .levels, levelSelectionMode == .dungeon else {
                return
            }
            let existingCampaign = catalog
            let preview = await Task.detached {
                guard
                    let campaign = existingCampaign
                        ?? (try? AdventureData.loadCampaign())
                else {
                    return nil as AdventureData?
                }
                return try? AdventureData.load(
                    mode: .dungeon,
                    campaign: campaign
                )
            }.value
            guard !Task.isCancelled else { return }
            dungeonPreview = preview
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
                ? "Previous Fighter"
                : "Next Fighter"
        )
    }

    private func fighterStat(
        icon: String,
        value: String,
        title: LocalizedStringKey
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
        _ title: LocalizedStringKey,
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
                        Text(player.fullName.uppercased())
                            .font(.title2.weight(.black))
                            .tracking(3)
                            .foregroundStyle(Color.titleColor)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)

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
        case .storyCast:
            StoryCastView(
                characters: catalog?.storyCast ?? [],
                mikaHair: catalog?.player.resolvedHair ?? .standard
            )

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
                    navigate(to: page == .levels ? levelsReturnPage : .main)
                }

                Text(
                    page == .levels
                        ? levelSelectionTitle
                        : page.title
                )
                .textCase(.uppercase)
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
        VStack(spacing: 10) {
            modeCard(.story, level: levels.first, count: levels.count)
            modeCard(
                .dungeon,
                level: dungeonLevels?.levels.first,
                count: dungeonLevels?.levels.count ?? 0
            )
            modeCard(
                .tutorial,
                level: prologues.first?.levels.first,
                count: prologues.count
            )
        }
    }

    private func modeCard(
        _ mode: GameMode,
        level: AdventureData.Level?,
        count: Int
    ) -> some View {
        let title: LocalizedStringKey =
            mode == .story
            ? "Story"
            : mode == .dungeon
                ? "Phantom Dungeon"
                : "Prologue"

        let action: LocalizedStringKey =
            mode == .story
            ? "Start Story"
            : mode == .dungeon
                ? "Select Dungeon"
                : "Select Prologue"

        return VStack(alignment: .leading, spacing: 6) {
            Button {
                startMode(mode)
            } label: {
                HStack(spacing: 12) {
                    if let level {
                        LevelMapPreview(
                            level: level,
                            bossTiles: [],
                            height: 82,
                            showsMarkers: false
                        )
                        .frame(width: 114)
                    } else {
                        Color.ghostSurfaceElevated
                            .frame(width: 114, height: 82)
                            .clipShape(.rect(cornerRadius: 12))
                            .accessibilityHidden(true)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(title)
                            .font(.headline)
                            .foregroundStyle(Color.titleColor)
                        if mode == .tutorial {
                            if count == 1, let level {
                                Text(level.name)
                                    .font(.caption)
                                    .foregroundStyle(Color.secondaryText)
                            } else {
                                Text("\(count) Prologues")
                                    .font(.caption)
                                    .foregroundStyle(Color.secondaryText)
                            }
                        } else if count > 0 {
                            Text(
                                mode == .dungeon
                                    ? "\(count) Fixed Maps · Random Run"
                                    : "\(count) Levels"
                            )
                            .font(.caption)
                            .foregroundStyle(Color.secondaryText)
                        }
                        Text(action)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color.ghostMint)
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(action)
            .accessibilityAddTraits(.isButton)

            if mode == .story {
                Button {
                    openLevelSelection(.story)
                } label: {
                    Text("Story Level Selection")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.ghostCyan)
                        .frame(
                            maxWidth: .infinity,
                            minHeight: 44,
                            alignment: .leading
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(10)
        .background { cardBackground() }
    }

    private struct MenuEntry: Identifiable {
        let page: Page
        let icon: String
        let title: LocalizedStringKey

        var id: Page { page }
    }

    private let menuEntries: [MenuEntry] = [
        .init(page: .levels, icon: "map", title: "Level"),
        .init(page: .fighters, icon: "person.2", title: "Fighter"),
        .init(page: .skins, icon: "tshirt", title: "Skins"),
        .init(page: .shop, icon: "bag", title: "Shop"),
        .init(page: .inventory, icon: "archivebox", title: "Items"),
        .init(page: .lab, icon: "flask", title: "Lab"),
        .init(page: .music, icon: "music.note", title: "Music"),
        .init(page: .settings, icon: "gearshape", title: "Setup"),
    ]

    private var menuButtons: some View {
        HStack(spacing: 6) {
            ForEach(menuEntries) { entry in
                compactMenuItem(
                    entry.page,
                    icon: entry.icon,
                    title: entry.title
                )
            }
        }
    }

    private func compactMenuItem(
        _ item: Page,
        icon: String,
        title: LocalizedStringKey
    ) -> some View {
        Button {
            if item == .levels {
                openLevelSelection(.story)
            } else {
                navigate(to: item)
            }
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
        .accessibilityLabel(Text(item.title))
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

            HStack(spacing: 8) {
                storyMenuButton(
                    "Main Characters",
                    icon: "characters"
                ) {
                    navigate(to: .storyCast)
                }

                storyMenuButton(
                    "Select Prologue",
                    icon: "prologue"
                ) {
                    startMode(.tutorial)
                }
            }

            Button {
                navigate(to: .modes)
            } label: {
                HStack(spacing: 8) {
                    PhantomIcon(name: "play", size: 22)

                    Text("PLAY")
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

    private var levelSelectionTitle: LocalizedStringKey {
        switch levelSelectionMode {
        case .story: "STORY LEVELS"
        case .dungeon: "DUNGEON LEVELS"
        case .tutorial: "PROLOGUE LEVELS"
        }
    }

    private var selectableLevels: [AdventureData.Level] {
        switch levelSelectionMode {
        case .story: levels
        case .dungeon: dungeonLevels?.levels ?? []
        case .tutorial: prologues.compactMap { $0.levels.first }
        }
    }

    private var levelsPage: some View {
        let maps = selectableLevels
        let bosses = Set(
            (catalog?.enemies ?? []).compactMap { enemy in
                enemy.bossName == nil ? nil : enemy.tile.first
            }
        )

        return VStack(alignment: .leading, spacing: 12) {
            if levelSelectionMode == .dungeon {
                randomDungeonCard
            }

            if maps.isEmpty {
                Text("No levels available")
                    .foregroundStyle(Color.secondaryText)
            } else {
                LevelMapPreview.legend(
                    showBoss: levelSelectionMode != .tutorial
                )
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            ForEach(maps.indices, id: \.self) { index in
                let level = maps[index]
                Button {
                    switch levelSelectionMode {
                    case .story:
                        beginAdventure(.story, level: index, prepared: nil)
                    case .dungeon:
                        beginAdventure(
                            .dungeon,
                            level: index,
                            prepared: dungeonLevels
                        )
                    case .tutorial:
                        beginAdventure(
                            .tutorial,
                            level: index,
                            prepared: prologues[index]
                        )
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 12) {
                        LevelMapPreview(level: level, bossTiles: bosses)

                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(
                                    levelSelectionMode == .tutorial
                                        ? "Prologue \(index + 1)"
                                        : "Level \(index + 1)"
                                )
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
                .accessibilityHint("Starts this level")
            }
        }
    }

    private var randomDungeonCard: some View {
        Button {
            beginAdventure(.dungeon, level: 0, prepared: nil)
        } label: {
            HStack(spacing: 12) {
                if let level = dungeonPreview?.levels.first {
                    LevelMapPreview(
                        level: level,
                        bossTiles: [],
                        height: 72,
                        showsMarkers: false
                    )
                    .frame(width: 108)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Start Random Run")
                        .font(.headline)
                        .foregroundStyle(Color.ghostMint)

                    Text("Procedurally Generated Maps")
                        .font(.caption)
                        .foregroundStyle(Color.secondaryText)
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
            .background { cardBackground() }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Start Random Run")
    }

    // MARK: - Settings

    private var settingsPage: some View {
        VStack(spacing: 12) {
            orientationSettings

            languageSettings

            MusicSettingsControls(music: music)
        }
    }

    private var orientationSettings: some View {
        VStack(alignment: .leading, spacing: 16) {

            sectionTitle(
                "Screen Orientation",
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
                    title: "Portrait",
                    icon: "iphone",
                    landscape: false
                )

                orientationButton(
                    title: "Landscape",
                    icon: "iphone.landscape",
                    landscape: true
                )
            }

            if orientationError {
                Label(
                    "This window does not currently support changing orientation.",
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

    // MARK: - Language Settings

    private var languageSettings: some View {
        VStack(alignment: .leading, spacing: 16) {
            sectionTitle(
                "Language",
                icon: "globe"
            )

            ForEach(AppLanguage.allCases) { language in
                languageButton(language)
            }
        }
        .padding(16)
        .background {
            cardBackground()
        }
    }

    private func storyMenuButton(
        _ title: LocalizedStringKey,
        icon: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                PhantomIcon(name: icon, size: 26)
                    .foregroundStyle(Color.ghostMint)

                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.titleColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 64)
            .background {
                cardBackground()
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(title))
    }

    private func languageButton(
        _ language: AppLanguage
    ) -> some View {

        let selected = appLanguage == language

        return Button {
            appLanguage = language
        } label: {
            HStack(spacing: 12) {
                Image(systemName: language.icon)
                    .frame(width: 24)

                Text(language.title)

                Spacer()

                Image(
                    systemName: selected
                        ? "checkmark.circle.fill"
                        : "circle"
                )
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(
                selected
                    ? Color.ghostMint
                    : Color.secondaryText
            )
            .padding(14)
            .frame(minHeight: 44)
            .background {
                cardBackground(selected: selected)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(
            selected ? .isSelected : []
        )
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
                "Story bosses award 65 credits. Dungeon portal rewards increase as you progress."
            )
            .font(.subheadline)
            .foregroundStyle(Color.secondaryText)

            if let catalog {
                sectionTitle("Fighters", icon: "person.2")
                ForEach(catalog.recruits) { fighter in
                    fighterCard(fighter, inShop: true)
                }
                sectionTitle("Mika Skins", icon: "tshirt")
                    .padding(.top, 8)
                ForEach(catalog.skins.filter { $0.price > 0 }) { skin in
                    skinCard(skin, inShop: true)
                }
            } else {
                Text("The catalog could not be loaded.")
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
                sectionTitle("Your Fighters", icon: "person.2")
                ForEach(
                    catalog.fighters.filter { inventory.owned.contains($0.id) }
                ) { fighter in
                    fighterCard(fighter, inShop: false)
                }
                sectionTitle("Your Mika Skins", icon: "tshirt")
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
                Button("Go to Shop", systemImage: "bag") {
                    navigate(to: .shop)
                }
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
                Button("Go to Shop", systemImage: "bag") {
                    navigate(to: .shop)
                }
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
            name: player.fullName,
            detail:
                "\(player.health) HP · \(player.human.speed.formatted()) Speed · \(player.ghost.damage) Ghost Damage · \(player.ghostDuration.formatted()) s Ghost Form",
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
            detail: "Outfit for Mika",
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
            if owned {
                return .init(
                    title: "Owned",
                    enabled: false
                )
            }

            let title: LocalizedStringKey =
                inventory.credits >= price
                ? "Buy · \(price) Credits"
                : "\(price) Credits Required"

            return .init(
                title: title,
                enabled: inventory.credits >= price
            )
        }

        if !owned {
            return .init(
                title: "Available in Shop",
                enabled: false
            )
        }

        if id == selection {
            return .init(
                title: "Selected",
                enabled: false
            )
        }

        return .init(
            title: "Select",
            enabled: true
        )
    }

    // MARK: - Orientation Button

    private func orientationButton(
        title: LocalizedStringKey,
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
            if item == .levels {
                openLevelSelection(.story)
            } else {
                navigate(to: item)
            }
        } label: {
            HStack(spacing: 12) {

                Image(systemName: icon)
                    .foregroundStyle(Color.ghostMint)
                    .frame(width: 24)

                Text(item.title)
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
        _ title: LocalizedStringKey,
        icon: String
    ) -> some View {
        Label(title, systemImage: icon)
            .textCase(.uppercase)
            .font(.headline.weight(.bold))
            .foregroundStyle(Color.ghostMint)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Card Background

    private func cardBackground(selected: Bool = false) -> some View {
        RoundedRectangle(cornerRadius: 14)
            .fill(selected ? Color.ghostSurfaceElevated : Color.ghostSurface)
            .overlay {
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(
                        selected ? Color.ghostCyan : Color.ghostBorder,
                        lineWidth: selected ? 2 : 1
                    )
            }
    }

    // MARK: - Navigation

    private func openLevelSelection(_ mode: GameMode) {
        levelSelectionMode = mode
        levelsReturnPage = page
        navigate(to: .levels)
    }

    private func startMode(_ mode: GameMode) {
        guard mode == .story else {
            openLevelSelection(mode)
            return
        }

        if prologueSeen {
            beginAdventure(.story, level: 0, prepared: nil)
        } else {
            beginAdventure(
                .tutorial,
                level: 0,
                prepared: prologues.first,
                precedesStory: true
            )
        }
    }

    private func beginAdventure(
        _ mode: GameMode,
        level: Int,
        prepared: AdventureData?,
        precedesStory: Bool = false
    ) {
        tutorialReturnsToStory = precedesStory
        selectedMode = mode
        selectedLevel = level
        selectedAdventure = prepared
        gameReturnPage = page
        navigate(to: .game)
    }

    private func finishPrologue() {
        if selectedLevel == 0 { prologueSeen = true }
        if tutorialReturnsToStory {
            tutorialReturnsToStory = false
            selectedLevel = 0
            selectedAdventure = nil
            selectedMode = .story
        } else {
            navigate(to: gameReturnPage)
        }
    }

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
                Text("Fighter Level \(advancement.level)")
                    .font(.headline)

                Spacer()

                Text("Points: \(progress.availablePoints)")
                    .foregroundStyle(Color.ghostMint)
            }
            ProgressView(
                value: Double(advancement.xp),
                total: Double(advancement.required)
            )
            .tint(.ghostMint)
            .accessibilityLabel("Experience Points")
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
                    .accessibilityLabel("Increase \(title(stat)) Rank")
                    .accessibilityValue("\(rank) of \(stat.maxRank)")
                }
            }
        }
        .padding(14)
        .background(Color.ghostSurface, in: .rect(cornerRadius: 14))
    }

    private func title(_ stat: FighterUpgrade) -> String {
        switch stat {
        case .ghostMastery:
            String(localized: "Ghost Mastery")
        case .power:
            String(localized: "Power")
        case .vitality:
            String(localized: "Vitality")
        }
    }

    private func effect(_ stat: FighterUpgrade) -> LocalizedStringKey {
        switch stat {
        case .ghostMastery:
            "+1 second of ghost form per rank"
        case .power:
            "+1 attack damage per rank"
        case .vitality:
            "+1 health point per rank"
        }
    }
}

private struct RosterCard: View {

    struct Action {
        let title: LocalizedStringKey
        let enabled: Bool
    }

    let name: String
    let detail: LocalizedStringKey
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
    MenuView(music: GameMusic(), preferLandscape: .constant(false))
}
