//
//  LevelMapPreview.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import SwiftUI

struct LevelMapPreview: View {
    private enum Marker {
        case start, boss, portal

        var symbol: String {
            switch self {
            case .start: "play.fill"
            case .boss: "crown.fill"
            case .portal: "circle.hexagongrid.fill"
            }
        }

        var color: Color {
            switch self {
            case .start: .white
            case .boss: .orange
            case .portal: .ghostMint
            }
        }

        var label: LocalizedStringKey {
            switch self {
            case .start: "Start"
            case .boss: "Boss"
            case .portal: "Portal"
            }
        }
    }

    private struct Map {
        let rows: [[Character]]
        let columns: Int
        let wallHeight: CGFloat

        func isFloor(row: Int, column: Int) -> Bool {
            rows.indices.contains(row) && rows[row].indices.contains(column)
                && rows[row][column] != "#"
        }

        func project(column: CGFloat, row: CGFloat, height: CGFloat = 0)
            -> CGPoint
        {
            CGPoint(x: 0.86 * (column - row), y: 0.46 * (column + row) - height)
        }
    }

    let level: AdventureData.Level
    let bossTiles: Set<Character>
    var height: CGFloat = 182
    var showsMarkers = true

    var body: some View {
        Canvas { context, size in
            let rows = level.map.map(Array.init)
            guard let columns = rows.first?.count, columns > 0 else { return }
            let map = Map(
                rows: rows,
                columns: columns,
                wallHeight: level.wallHeight / 30 * 0.68
            )
            draw(map, in: context, size: size)
        }
        .frame(height: height)
        .background {
            RoundedRectangle(cornerRadius: 12)
                .fill(
                    RadialGradient(
                        colors: [
                            color(level.wall).opacity(0.35),
                            Color.black.opacity(0.48),
                        ],
                        center: .center,
                        startRadius: 1,
                        endRadius: 220
                    )
                )
        }
        .accessibilityHidden(true)
    }

    static func legend(showBoss: Bool) -> some View {
        HStack(spacing: 16) {
            ForEach(
                showBoss ? [Marker.start, .boss, .portal] : [.start, .portal],
                id: \.self
            ) { marker in
                Label {
                    Text(marker.label)
                } icon: {
                    Image(systemName: marker.symbol)
                        .foregroundStyle(marker.color)
                }
            }
        }
        .font(.caption)
        .foregroundStyle(Color.secondaryText)
    }

    private func draw(_ map: Map, in context: GraphicsContext, size: CGSize) {
        let width = CGFloat(map.columns + map.rows.count) * 0.86
        let height =
            CGFloat(map.columns + map.rows.count) * 0.46 + map.wallHeight
        let padding: CGFloat = showsMarkers ? 30 : 14
        let scale = min(
            max(0, size.width - padding) / width,
            max(0, size.height - padding) / height
        )
        guard scale > 0 else { return }

        let minX = -CGFloat(map.rows.count) * 0.86
        let origin = CGPoint(
            x: (size.width - width * scale) / 2 - minX * scale,
            y: (size.height - height * scale) / 2 + map.wallHeight * scale
        )

        var floor = Path()
        var alternateFloor = Path()
        var caps = Path()
        var leftWalls = Path()
        var rightWalls = Path()
        var markers: [(Marker, CGPoint)] = []
        for (row, tiles) in map.rows.enumerated() {
            for (column, tile) in tiles.enumerated() {
                let x = CGFloat(column)
                let y = CGFloat(row)
                let base = [
                    map.project(column: x, row: y),
                    map.project(column: x + 1, row: y),
                    map.project(column: x + 1, row: y + 1),
                    map.project(column: x, row: y + 1),
                ]
                if tile == "#" {
                    let bordersRoute =
                        map.isFloor(row: row - 1, column: column)
                        || map.isFloor(row: row + 1, column: column)
                        || map.isFloor(row: row, column: column - 1)
                        || map.isFloor(row: row, column: column + 1)
                    guard bordersRoute else { continue }
                    let top = base.map {
                        CGPoint(x: $0.x, y: $0.y - map.wallHeight)
                    }
                    append(top, to: &caps)
                    if map.isFloor(row: row + 1, column: column) {
                        append(
                            [top[2], top[3], base[3], base[2]],
                            to: &leftWalls
                        )
                    }
                    if map.isFloor(row: row, column: column + 1) {
                        append(
                            [top[1], top[2], base[2], base[1]],
                            to: &rightWalls
                        )
                    }
                } else {
                    if (row + column).isMultiple(of: 2) {
                        append(base, to: &floor)
                    } else {
                        append(base, to: &alternateFloor)
                    }
                    let point = map.project(column: x + 0.5, row: y + 0.5)
                    switch tile {
                    case "P": markers.append((.start, point))
                    case "O": markers.append((.portal, point))
                    case _ where bossTiles.contains(tile):
                        markers.append((.boss, point))
                    default: break
                    }
                }
            }
        }

        var terrain = context
        terrain.translateBy(x: origin.x, y: origin.y)
        terrain.scaleBy(x: scale, y: scale)
        terrain.fill(floor, with: .color(color(level.floor, lightness: 0.13)))
        terrain.fill(
            alternateFloor,
            with: .color(color(level.floor, lightness: 0.18))
        )
        terrain.fill(
            leftWalls,
            with: .color(color(level.wall, lightness: -0.45))
        )
        terrain.fill(
            rightWalls,
            with: .color(color(level.wall, lightness: -0.25))
        )
        terrain.fill(caps, with: .color(color(level.wall, lightness: 0.32)))

        guard showsMarkers else { return }
        for (marker, point) in markers {
            let position = CGPoint(
                x: origin.x + point.x * scale,
                y: origin.y + point.y * scale
            )
            let badge = Path(
                ellipseIn: CGRect(
                    x: position.x - 7,
                    y: position.y - 7,
                    width: 14,
                    height: 14
                )
            )
            let tint = marker == .portal ? color(level.portal) : marker.color
            context.fill(badge, with: .color(.black.opacity(0.9)))
            context.stroke(badge, with: .color(tint), lineWidth: 1)
            context.draw(
                Text(Image(systemName: marker.symbol))
                    .font(.system(size: 8, weight: .semibold))
                    .foregroundStyle(tint),
                at: position
            )
        }
    }

    private func append(_ corners: [CGPoint], to path: inout Path) {
        path.addLines(corners)
        path.closeSubpath()
    }

    private func color(_ hex: String, lightness: Double = 0) -> Color {
        let value = UInt32(hex, radix: 16) ?? 0
        func channel(_ shift: Int) -> Double {
            let component = Double((value >> shift) & 255) / 255
            return component * (1 - abs(lightness)) + max(0, lightness)
        }
        return Color(red: channel(16), green: channel(8), blue: channel(0))
    }
}
