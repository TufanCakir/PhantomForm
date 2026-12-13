//
//  MikaSkin.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import Foundation

// MARK: - Fighter Style

nonisolated enum FighterStyle: String, Codable, CaseIterable, Identifiable,
    Sendable
{

    // MARK: Original
    case classic

    // MARK: Fighters
    case nova
    case atlas
    case nyx
    case vex
    case echo
    case kairo
    case zero

    // MARK: Skins
    case aurora
    case street
    case ectoplasm
    case crimson
    case void
    case glacier
    case solar
    case spectral
    case monochrome
    case royal
    case sovereign

    var id: String { rawValue }

    var isFighter: Bool {
        switch self {
        case .classic, .nova, .atlas, .nyx,
            .vex, .echo, .kairo, .zero:
            true
        default:
            false
        }
    }

    var isSkin: Bool {
        self == .classic || !isFighter
    }

    static var fighters: [Self] {
        allCases.filter { $0.isFighter }
    }

    static var skins: [Self] {
        allCases.filter { $0.isSkin }
    }
}

// MARK: - Fighter Inventory

nonisolated struct FighterInventory: Codable {

    static let maximumCredits = 999_999
    static let startingCredits = 130

    private(set) var credits = startingCredits
    private(set) var owned: Set<String> = ["mika", "classic"]

    var fighterID = "mika"
    var skinID = "classic"

    // Optional for compatibility with older save files.
    private var fighterProgress: [String: FighterProgress]?

    // MARK: - Initialization

    init(
        legacyAurora: Bool = false,
        legacySkinID: String = "classic"
    ) {
        if legacyAurora {
            owned.insert("aurora")

            if legacySkinID == "aurora" {
                skinID = "aurora"
            }
        }
    }

    // MARK: - Ownership

    func owns(_ id: String) -> Bool {
        owned.contains(id)
    }

    func canPurchase(id: String, price: Int) -> Bool {
        !id.isEmpty && price >= 0 && price <= credits && !owns(id)
    }

    // MARK: - Purchase

    @discardableResult
    mutating func purchase(id: String, price: Int) -> Bool {
        guard canPurchase(id: id, price: price) else {
            return false
        }

        credits -= price
        owned.insert(id)

        return true
    }

    // MARK: - Selection

    @discardableResult
    mutating func selectFighter(_ id: String) -> Bool {
        guard owns(id) else { return false }

        if id != "mika" {
            guard let style = FighterStyle(rawValue: id),
                style.isFighter,
                style != .classic
            else {
                return false
            }
        }

        fighterID = id
        return true
    }

    @discardableResult
    mutating func selectSkin(_ id: String) -> Bool {
        guard owns(id),
            let style = FighterStyle(rawValue: id),
            style.isSkin
        else {
            return false
        }

        skinID = id
        return true
    }

    // MARK: - Progress

    func progress(for fighterID: String) -> FighterProgress {
        fighterProgress?[fighterID] ?? FighterProgress()
    }

    private mutating func saveProgress(
        _ progress: FighterProgress,
        for fighterID: String
    ) {
        if fighterProgress == nil {
            fighterProgress = [:]
        }

        fighterProgress?[fighterID] = progress
    }

    // MARK: - Combat

    mutating func recordDefeat(
        fighterID: String,
        isBoss: Bool
    ) {
        guard owns(fighterID) else { return }

        var progress = progress(for: fighterID)
        progress.recordDefeat(isBoss: isBoss)

        saveProgress(progress, for: fighterID)
    }

    // MARK: - Upgrades

    @discardableResult
    mutating func upgrade(
        fighterID: String,
        stat: FighterUpgrade
    ) -> Bool {
        guard owns(fighterID) else { return false }

        var progress = progress(for: fighterID)

        guard progress.spendPoint(on: stat) else {
            return false
        }

        saveProgress(progress, for: fighterID)
        return true
    }

    // MARK: - Currency

    mutating func awardCredits(_ amount: Int) {
        let balance = min(
            Self.maximumCredits,
            max(0, credits)
        )

        let available = Self.maximumCredits - balance

        credits = balance + min(max(0, amount), available)
    }
}
