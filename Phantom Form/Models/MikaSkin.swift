//
//  MikaSkin.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import Foundation

// MARK: - Fighter Style

nonisolated struct FighterStyle: Decodable, Equatable, Sendable {
    enum Preset: String, Decodable, Sendable {
        case classic, nova, atlas, nyx, vex, echo, kairo, zero
        case aurora, street, ectoplasm, crimson, void, glacier, solar
        case spectral, monochrome, royal, sovereign
    }

    struct Colors: Decodable, Equatable, Sendable {
        let top: String
        let accent: String
        let pants: String
        let ghost: String
    }

    let preset: Preset
    let colors: Colors?

    static let classic = FighterStyle()

    private init() {
        preset = .classic
        colors = nil
    }

    // Existing entries use a preset name. Custom outfits add four RGB colors.
    init(from decoder: Decoder) throws {
        if let name = try? decoder.singleValueContainer().decode(String.self) {
            guard let value = Preset(rawValue: name) else {
                throw DecodingError.dataCorrupted(
                    .init(
                        codingPath: decoder.codingPath,
                        debugDescription: "Unknown style: \(name)"
                    )
                )
            }
            preset = value
            colors = nil
        } else {
            let fields = try decoder.container(keyedBy: CodingKeys.self)
            preset = try fields.decode(Preset.self, forKey: .preset)
            let palette = try Colors(from: decoder)
            guard
                [palette.top, palette.accent, palette.pants, palette.ghost]
                    .allSatisfy({
                        $0.utf8.count == 6 && $0.allSatisfy(\.isHexDigit)
                    })
            else {
                throw DecodingError.dataCorrupted(
                    .init(
                        codingPath: decoder.codingPath,
                        debugDescription: "Expected RRGGBB"
                    )
                )
            }
            colors = palette
        }
    }

    private enum CodingKeys: String, CodingKey { case preset }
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
