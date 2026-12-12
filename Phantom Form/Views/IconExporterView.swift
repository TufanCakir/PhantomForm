//
//  IconExporterView.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import Photos
import SwiftUI

struct IconExporterView: View {

    @State private var exportMessage = "Bereit zum Export"

    var body: some View {
        VStack(spacing: 25) {
            GreenAppIcon()
                .frame(width: 250, height: 250)
                .clipShape(RoundedRectangle(cornerRadius: 55))
                .shadow(radius: 10)

            Button("AppIcon.png (1024x1024) speichern") {
                exportIcon()
            }
            .buttonStyle(.borderedProminent)
            .tint(.green)

            if let uiImage = ImageRenderer(content: GreenAppIcon()).uiImage {
                ShareLink(
                    item: Image(uiImage: uiImage),
                    preview: SharePreview(
                        "AppIcon",
                        image: Image(uiImage: uiImage)
                    )
                ) {
                    Label(
                        "Icon direkt teilen / sichern",
                        systemImage: "square.and.arrow.up"
                    )
                }
                .buttonStyle(.bordered)
            }

            Text(exportMessage)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
        }
    }

    @MainActor
    func exportIcon() {
        let renderer = ImageRenderer(content: GreenAppIcon())
        renderer.scale = 1.0

        guard let uiImage = renderer.uiImage,
            let pngData = uiImage.pngData()
        else {
            exportMessage = "Fehler beim Rendern des Bildes."
            return
        }

        let url = FileManager.default.urls(
            for: .documentDirectory,
            in: .userDomainMask
        )[0]
        .appendingPathComponent("AppIcon.png")

        do {
            try pngData.write(to: url)
            print("✅ AppIcon lokal gespeichert unter:\n\(url.path)")
        } catch {
            print("❌ Lokaler Speicherfehler: \(error.localizedDescription)")
        }

        saveToPhotoLibrary(pngData: pngData)
    }

    private func saveToPhotoLibrary(pngData: Data) {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                Task { @MainActor in
                    exportMessage =
                        "Zugriff auf Fotos verweigert. Bitte in den Einstellungen erlauben."
                }
                return
            }

            PHPhotoLibrary.shared().performChanges({
                let creationRequest = PHAssetCreationRequest.forAsset()
                creationRequest.addResource(
                    with: .photo,
                    data: pngData,
                    options: nil
                )
            }) { success, error in
                Task { @MainActor in
                    if success {
                        exportMessage =
                            "✅ Erfolgreich in Fotos & Dateien gespeichert!"
                    } else if let error = error {
                        exportMessage =
                            "Fehler beim Speichern in Fotos: \(error.localizedDescription)"
                    }
                }
            }
        }
    }
}

#Preview {
    IconExporterView()
}
