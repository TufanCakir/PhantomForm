//
//  IconData.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import Foundation

nonisolated struct IconData: Decodable, Sendable {

    struct Segment: Decodable, Sendable {

        let points: [[Double]]
        let closed: Bool
    }

    let filled: Bool
    let paths: [Segment]
}
