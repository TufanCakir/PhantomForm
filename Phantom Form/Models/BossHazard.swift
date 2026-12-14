//
//  StoryData.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 14.12.26.
//

import CoreGraphics
import Foundation

nonisolated enum BossHazard {
    case circle(center: CGPoint, radius: CGFloat)
    case ring(center: CGPoint, outer: CGFloat, inner: CGFloat)
    case lane(
        origin: CGPoint,
        direction: CGVector,
        length: CGFloat,
        halfWidth: CGFloat
    )

    var origin: CGPoint {
        switch self {
        case .circle(let center, _), .ring(let center, _, _): center
        case .lane(let origin, _, _, _): origin
        }
    }

    func contains(_ point: CGPoint) -> Bool {
        let dx = point.x - origin.x
        let dy = point.y - origin.y
        switch self {
        case .circle(_, let radius):
            return hypot(dx, dy) <= radius
        case .ring(_, let outer, let inner):
            return (inner...outer).contains(hypot(dx, dy))
        case .lane(_, let direction, let length, let halfWidth):
            let along = dx * direction.dx + dy * direction.dy
            let across = abs(dx * direction.dy - dy * direction.dx)
            return (0...length).contains(along) && across <= halfWidth
        }
    }

    func path(project: (CGPoint) -> CGPoint) -> CGPath {
        let path = CGMutablePath()

        func append(_ points: [CGPoint]) {
            path.addLines(between: points.map(project))
            path.closeSubpath()
        }

        func circle(_ center: CGPoint, radius: CGFloat, winding: CGFloat = 1)
            -> [CGPoint]
        {
            (0..<48).map { index in
                let angle = CGFloat(index) * .pi / 24 * winding
                return CGPoint(
                    x: center.x + cos(angle) * radius,
                    y: center.y + sin(angle) * radius
                )
            }
        }

        switch self {
        case .circle(let center, let radius):
            append(circle(center, radius: radius))
        case .ring(let center, let outer, let inner):
            append(circle(center, radius: outer))
            append(circle(center, radius: inner, winding: -1))
        case .lane(let origin, let direction, let length, let halfWidth):
            let end = CGPoint(
                x: origin.x + direction.dx * length,
                y: origin.y + direction.dy * length
            )
            let normal = CGVector(
                dx: -direction.dy * halfWidth,
                dy: direction.dx * halfWidth
            )
            append([
                CGPoint(x: origin.x + normal.dx, y: origin.y + normal.dy),
                CGPoint(x: end.x + normal.dx, y: end.y + normal.dy),
                CGPoint(x: end.x - normal.dx, y: end.y - normal.dy),
                CGPoint(x: origin.x - normal.dx, y: origin.y - normal.dy),
            ])
        }

        return path
    }
}
