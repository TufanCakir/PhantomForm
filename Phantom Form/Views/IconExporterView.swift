//
//  IconExporterView.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import Photos
import SwiftUI

struct IconExporterView: View {

    private struct PresetHexColor: Identifiable {
        let id = UUID()
        let name: LocalizedStringKey
        let hex: String

        var color: Color {
            Color(hex: hex)
        }
    }

    private let hexPresets: [PresetHexColor] = [
        .init(name: "Phantom Black", hex: "#080B12"),
        .init(name: "Ghost Surface", hex: "#111925"),
        .init(name: "Phantom Blue", hex: "#22315C"),
        .init(name: "Ghost Mint", hex: "#87FFC4"),
        .init(name: "Ghost Cyan", hex: "#00E5FF"),
        .init(name: "Ghost Green", hex: "#00FF88"),
        .init(name: "Ghost Violet", hex: "#A78BFA"),
        .init(name: "Ghost White", hex: "#F2F5FA"),
        .init(name: "Ghost World", hex: "#102C26"),
        .init(name: "Ghost Danger", hex: "#FF5470"),
    ]

    @State private var backgroundColor: Color = .backgroundColor
    @State private var textColor: Color = .titleColor
    @State private var fontScale: CGFloat = 0.52
    @State private var letterSpacingRatio: CGFloat = 0.02
    @State private var exportMessage: LocalizedStringKey = "Ready to export"
    @State private var showCustomColors = false

    private var iconView: some View {
        AppIcon(
            backgroundColor: backgroundColor,
            textColor: textColor,
            fontScale: fontScale,
            letterSpacingRatio: letterSpacingRatio
        )
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ScrollView {
                    VStack(spacing: 20) {
                        iconView
                            .frame(width: 250, height: 250)
                            .clipShape(RoundedRectangle(cornerRadius: 55))
                            .shadow(radius: 10)

                        VStack(spacing: 14) {
                            ColorPicker(
                                "Background Color",
                                selection: $backgroundColor,
                                supportsOpacity: false
                            )

                            ColorPicker(
                                "Text Color",
                                selection: $textColor,
                                supportsOpacity: false
                            )

                            Divider()
                                .overlay(Color.titleColor.opacity(0.14))

                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text("Font Size")
                                    Spacer()
                                    Text(
                                        fontScale,
                                        format: .percent.precision(
                                            .fractionLength(0)
                                        )
                                    )
                                    .monospacedDigit()
                                    .foregroundStyle(
                                        Color.titleColor.opacity(0.65)
                                    )
                                }
                                Slider(value: $fontScale, in: 0.25...0.78)
                            }

                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text("Letter Spacing")
                                    Spacer()
                                    Text(
                                        letterSpacingRatio,
                                        format: .percent.precision(
                                            .fractionLength(0)
                                        )
                                    )
                                    .monospacedDigit()
                                    .foregroundStyle(
                                        Color.titleColor.opacity(0.65)
                                    )
                                }
                                Slider(
                                    value: $letterSpacingRatio,
                                    in: -0.04...0.14
                                )
                            }
                        }
                        .padding(14)
                        .background(
                            Color.phantomBlue.opacity(0.22),
                            in: RoundedRectangle(cornerRadius: 16)
                        )
                        .overlay {
                            RoundedRectangle(cornerRadius: 16)
                                .strokeBorder(
                                    Color.phantomBlue.opacity(0.55),
                                    lineWidth: 1
                                )
                        }

                        Button {
                            exportIcon()
                        } label: {
                            Label(
                                "Save App Icon",
                                systemImage: "square.and.arrow.down"
                            )
                        }
                        .buttonStyle(
                            GhostButtonStyle(variant: .primary)
                        )
                        .tint(Color.phantomBlue)

                        if let uiImage = renderIconImage() {
                            ShareLink(
                                item: Image(uiImage: uiImage),
                                preview: SharePreview(
                                    "App Icon",
                                    image: Image(uiImage: uiImage)
                                )
                            ) {
                                Label(
                                    "Share / Save Icon",
                                    systemImage: "square.and.arrow.up"
                                )
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(Color.phantomBlue)
                        }

                        Text(exportMessage)
                            .font(.caption)
                            .foregroundStyle(Color.titleColor)
                            .multilineTextAlignment(.center)
                    }
                    .padding(20)
                }
                .foregroundStyle(Color.titleColor)
                .tint(Color.startColor)
                .background(Color.backgroundColor.ignoresSafeArea())

                if showCustomColors {
                    customColorOverlay
                        .transition(
                            .opacity.combined(with: .scale(scale: 0.96))
                        )
                        .zIndex(10)
                }
            }
            .animation(.easeOut(duration: 0.18), value: showCustomColors)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showCustomColors.toggle()
                    } label: {
                        Label("Custom Colors", systemImage: "paintpalette")
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var customColorOverlay: some View {
        ZStack {
            Color.backgroundColor.opacity(0.75)
                .ignoresSafeArea()
                .onTapGesture {
                    showCustomColors = false
                }

            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Custom Colors")
                        .font(.headline)
                        .foregroundStyle(Color.titleColor)

                    Spacer()

                    Button("Done") {
                        showCustomColors = false
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.startColor)
                }

                presetGroup(
                    title: "Background",
                    selection: $backgroundColor
                )

                Divider()
                    .overlay(Color.titleColor.opacity(0.16))

                presetGroup(
                    title: "Text",
                    selection: $textColor
                )
            }
            .padding(18)
            .background(
                Color.phantomBlue.opacity(0.95),
                in: RoundedRectangle(cornerRadius: 20)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 20)
                    .strokeBorder(
                        Color.startColor.opacity(0.45),
                        lineWidth: 1.2
                    )
            }
            .padding(24)
        }
    }

    private func presetGroup(
        title: LocalizedStringKey,
        selection: Binding<Color>
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.titleColor)

            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 78), spacing: 8)],
                spacing: 8
            ) {
                ForEach(hexPresets) { preset in
                    Button {
                        selection.wrappedValue = preset.color
                    } label: {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(preset.color)
                                .frame(width: 16, height: 16)
                                .overlay {
                                    Circle()
                                        .strokeBorder(
                                            Color.titleColor.opacity(0.35),
                                            lineWidth: 1
                                        )
                                }

                            Text(preset.name)
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(Color.titleColor)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            Color.backgroundColor.opacity(0.55),
                            in: Capsule()
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @MainActor
    private func renderIconImage(
        size: CGSize = CGSize(width: 1024, height: 1024)
    ) -> UIImage? {
        let renderer = ImageRenderer(
            content: iconView.frame(width: size.width, height: size.height)
        )
        renderer.scale = 1.0
        renderer.isOpaque = true
        return renderer.uiImage
    }

    @MainActor
    func exportIcon() {
        guard let uiImage = renderIconImage(),
            let pngData = uiImage.pngData()
        else {
            exportMessage = "Failed to render image."
            return
        }

        let url = FileManager.default.urls(
            for: .documentDirectory,
            in: .userDomainMask
        )[0]
        .appendingPathComponent("AppIcon.png")

        do {
            try pngData.write(to: url)
            print("✅ App icon saved locally at:\n\(url.path)")
        } catch {
            print("❌ Local storage error: \(error.localizedDescription)")
        }

        saveToPhotoLibrary(pngData: pngData)
    }

    private func saveToPhotoLibrary(pngData: Data) {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                Task { @MainActor in
                    exportMessage =
                        "Photo library access denied. Please allow access in Settings."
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
                            "Successfully saved to Photos!"
                    } else if let error {
                        exportMessage =
                            "Failed to save to Photos: \(error.localizedDescription)"
                    } else {
                        exportMessage =
                            "Failed to save to Photos."
                    }
                }
            }
        }
    }
}

#Preview {
    IconExporterView()
}
