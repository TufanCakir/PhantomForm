//
//  AdventureHUD.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 28.12.26.
//

import SwiftUI

struct AdventureHUD: View {

    let status: AdventureScene.Status
    let playerName: String

    private var formColor: Color {
        status.isGhost ? .phantomForm : .humanForm
    }

    var body: some View {
        VStack(spacing: 8) {
            playerPanel

            if let boss = status.boss {
                bossPanel(boss)
            }
        }
        .allowsHitTesting(false)
    }

    // MARK: - Player Panel

    private var playerPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            levelHeader

            Rectangle()
                .fill(Color.ghostBorder)
                .frame(height: 1)

            playerHealth

            objective
        }
        .padding(12)
        .background(
            Color.ghostSurface.opacity(0.94),
            in: .rect(cornerRadius: 14)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(Color.ghostBorder, lineWidth: 1)
        }
    }

    // MARK: - Level Header

    private var levelHeader: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("CURRENT AREA")
                    .font(.caption2.weight(.semibold))
                    .tracking(1.2)
                    .foregroundStyle(Color.secondaryText)

                Text(status.level)
                    .font(.headline)
                    .foregroundStyle(Color.titleColor)
            }

            Spacer(minLength: 0)

            VStack(spacing: 3) {
                Text("LEVEL")
                    .font(.caption2.weight(.semibold))
                    .tracking(1)
                    .foregroundStyle(Color.secondaryText)

                Text("\(status.levelNumber) / \(status.levelCount)")
                    .font(.subheadline.bold().monospacedDigit())
                    .foregroundStyle(Color.ghostMint)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(
                Color.ghostSurfaceElevated,
                in: .rect(cornerRadius: 8)
            )
        }
    }

    // MARK: - Player Health

    private var playerHealth: some View {
        HStack(spacing: 10) {
            Image(
                systemName: status.isGhost
                    ? "bolt.fill"
                    : "person.fill"
            )
            .font(.system(size: 20, weight: .semibold))
            .foregroundStyle(formColor)
            .frame(width: 44, height: 44)
            .background(
                Color.ghostSurfaceElevated,
                in: .rect(cornerRadius: 10)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(
                        formColor.opacity(0.4),
                        lineWidth: 1
                    )
            }
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 6) {
                    Text(playerName)
                        .font(.subheadline.bold())
                        .foregroundStyle(Color.titleColor)

                    Text(status.isGhost ? "GHOST" : "HUMAN")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(formColor)

                    Spacer(minLength: 0)

                    Text("\(status.health) / \(status.maxHealth) HP")
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(Color.healthColor)
                }

                AdventureHealthBar(
                    value: status.health,
                    maximum: status.maxHealth,
                    accent: .healthColor,
                    height: 9
                )
                .accessibilityLabel("Player Health")
            }
        }
    }

    // MARK: - Objective

    private var objective: some View {
        HStack(spacing: 8) {
            Image(
                systemName: status.portalOpen
                    ? "circle.hexagongrid.fill"
                    : "scope"
            )
            .foregroundStyle(
                status.portalOpen
                    ? Color.ghostMint
                    : Color.enemyColor
            )

            if status.portalOpen {
                Text("Portal Open")
                    .foregroundStyle(Color.ghostMint)

                Spacer()

                Image(systemName: "arrow.right")
                    .foregroundStyle(Color.ghostMint)
            } else {
                Text("Remaining Ghosts")
                    .foregroundStyle(Color.secondaryText)

                Spacer()

                Text(status.enemies, format: .number)
                    .fontWeight(.bold)
                    .monospacedDigit()
                    .foregroundStyle(Color.enemyColor)
            }
        }
        .font(.caption.weight(.medium))
    }

    // MARK: - Boss Panel

    private func bossPanel(
        _ boss: AdventureScene.BossStatus
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: "exclamationmark.shield.fill")
                    .font(.title2)
                    .foregroundStyle(Color.bossColor)

                VStack(alignment: .leading, spacing: 3) {
                    Text("BOSS ENCOUNTER")
                        .font(.caption2.weight(.bold))
                        .tracking(1.2)
                        .foregroundStyle(Color.bossColor)

                    Text(boss.name)
                        .font(.headline)
                        .foregroundStyle(Color.titleColor)
                }

                Spacer()

                if boss.phaseCount > 1 {
                    Text("Phase \(boss.phase)/\(boss.phaseCount)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(Color.secondaryText)
                }
            }

            AdventureHealthBar(
                value: boss.health,
                maximum: boss.maxHealth,
                accent: .bossColor,
                height: 7
            )
            .accessibilityLabel("Boss Health")

            Text("\(boss.health) / \(boss.maxHealth) HP")
                .font(.caption2.monospacedDigit())
                .foregroundStyle(Color.secondaryText)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(12)
        .background(
            Color.ghostSurface.opacity(0.94),
            in: .rect(cornerRadius: 14)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(
                    Color.bossColor.opacity(0.35),
                    lineWidth: 1
                )
        }
    }
}
