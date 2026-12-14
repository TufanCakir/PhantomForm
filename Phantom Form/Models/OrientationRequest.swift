//
//  OrientationRequest.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import SwiftUI
import UIKit

struct OrientationRequest: UIViewRepresentable {

    let landscape: Bool
    let active: Bool
    let reportFailure: (Bool) -> Void

    func makeUIView(context: Context) -> SceneView {
        SceneView()
    }

    func updateUIView(_ uiView: SceneView, context: Context) {
        uiView.configure(
            landscape: landscape,
            active: active,
            reportFailure: reportFailure
        )
    }

    final class SceneView: UIView {

        private var landscape = false
        private var active = false
        private var failed = false
        private var lastRequest: Bool?
        private weak var lastScene: UIWindowScene?
        private var reportFailure: ((Bool) -> Void)?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            applyOrientation()
        }

        func configure(
            landscape: Bool,
            active: Bool,
            reportFailure: @escaping (Bool) -> Void
        ) {
            if active, !self.active, failed { lastRequest = nil }
            self.landscape = landscape
            self.active = active
            self.reportFailure = reportFailure

            applyOrientation()
        }

        private func applyOrientation() {
            guard
                active, let scene = window?.windowScene,
                reportFailure != nil,
                lastScene !== scene || lastRequest != landscape
            else {
                return
            }

            lastScene = scene
            lastRequest = landscape

            let requested = landscape

            Task { @MainActor [weak self, weak scene] in
                guard
                    let self,
                    let scene,
                    self.window?.windowScene === scene,
                    self.active, self.landscape == requested
                else {
                    if self?.lastRequest == requested {
                        self?.lastRequest = nil
                    }
                    return
                }

                self.failed = false
                self.reportFailure?(false)

                scene.requestGeometryUpdate(
                    .iOS(
                        interfaceOrientations: requested
                            ? .landscape
                            : .portrait
                    )
                ) { [weak self] _ in
                    guard
                        let self,
                        self.landscape == requested
                    else {
                        return
                    }

                    self.failed = true
                    self.reportFailure?(true)
                }
            }
        }
    }
}
