//
//  MusicView.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import SwiftUI
struct MusicView: View {
    let music: GameMusic
    // MARK: - Body
    var body: some View {
        VStack(spacing: 16) {
            playerCard
            trackList
            MusicSettingsControls(music: music)
        }
        .frame(maxWidth: .infinity)
    }
    // MARK: - Player Card
    private var playerCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            playerHeader
            if music.isLoading {
                loadingState
            } else if music.loadFailed {
                errorState
            } else if music.waveform.isEmpty {
                loadingState
            } else {
                playbackTimeline
                playbackControls
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Color.ghostSurface,
            in: .rect(cornerRadius: 16)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(Color.ghostBorder)
                .allowsHitTesting(false)
        }
    }
    // MARK: - Header
    private var playerHeader: some View {
        HStack(spacing: 12) {
            Image(systemName: "waveform")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(Color.ghostMint)
                .frame(width: 56, height: 56)
                .background(
                    Color.ghostSurfaceElevated,
                    in: .rect(cornerRadius: 12)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(Color.ghostBorder)
                }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
                Text("PHANTOM SOUNDTRACK")
                    .font(.caption2.weight(.black))
                    .tracking(1.5)
                    .foregroundStyle(Color.secondaryText)
                Text(music.title)
                    .font(.title2.weight(.black))
                    .foregroundStyle(Color.titleColor)
                    .lineLimit(2)
                playbackStatus
            }
            Spacer(minLength: 0)
        }
    }
    // MARK: - Playback Status
    private var playbackStatus: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(
                    music.isPlaying
                        ? Color.ghostMint
                        : Color.secondaryText
                )
                .frame(width: 6, height: 6)
            Text(
                music.isPlaying
                    ? "NOW PLAYING"
                    : "PAUSED"
            )
            .font(.caption2.weight(.black))
            .tracking(1)
        }
        .foregroundStyle(
            music.isPlaying
                ? Color.ghostMint
                : Color.secondaryText
        )
        .accessibilityLabel(
            music.isPlaying
                ? "Music is playing"
                : "Music is paused"
        )
    }
    // MARK: - Timeline
    private var playbackTimeline: some View {
        TimelineView(
            .periodic(from: .now, by: 0.1)
        ) { _ in
            let duration = music.duration
            let elapsed = music.position
            let progress =
                duration > 0
                ? min(1, max(0, elapsed / duration))
                : 0
            VStack(spacing: 10) {
                waveform(progress: progress)
                HStack {
                    Text(time(elapsed))
                        .foregroundStyle(Color.ghostCyan)
                    Spacer()
                    Text(time(duration))
                        .foregroundStyle(Color.secondaryText)
                }
                .font(.caption.monospacedDigit().bold())
                progressBar(progress: progress)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Playback Progress")
            .accessibilityValue(
                "\(time(elapsed)) of \(time(duration))"
            )
        }
    }
    // MARK: - Waveform
    private func waveform(progress: Double) -> some View {
        Canvas { context, size in
            let samples = music.waveform
            let count = samples.count
            guard count > 0 else { return }
            let step = size.width / CGFloat(count)
            // Center Line
            var centerLine = Path()
            centerLine.move(
                to: CGPoint(x: 0, y: size.height / 2)
            )
            centerLine.addLine(
                to: CGPoint(
                    x: size.width,
                    y: size.height / 2
                )
            )
            context.stroke(
                centerLine,
                with: .color(Color.ghostBorder),
                lineWidth: 1
            )
            // Audio Samples
            for (index, amplitude) in samples.enumerated() {
                let normalized = min(
                    1,
                    max(0, CGFloat(amplitude))
                )
                let height = max(
                    3,
                    size.height * normalized * 0.85
                )
                let rect = CGRect(
                    x: CGFloat(index) * step + step * 0.15,
                    y: (size.height - height) / 2,
                    width: step * 0.7,
                    height: height
                )
                let played =
                    Double(index) / Double(count) < progress
                let color: Color =
                    played
                    ? .ghostCyan
                    : .ghostViolet.opacity(0.45)
                context.fill(
                    Path(
                        roundedRect: rect,
                        cornerRadius: step * 0.35
                    ),
                    with: .color(color)
                )
            }
            // Playback Cursor
            let cursorX = size.width * CGFloat(progress)
            var cursor = Path()
            cursor.move(
                to: CGPoint(x: cursorX, y: 0)
            )
            cursor.addLine(
                to: CGPoint(
                    x: cursorX,
                    y: size.height
                )
            )
            context.stroke(
                cursor,
                with: .color(Color.ghostWhite),
                lineWidth: 1.5
            )
        }
        .frame(height: 100)
        .padding(10)
        .background(
            Color.backgroundColor,
            in: .rect(cornerRadius: 12)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Color.ghostBorder)
        }
        .accessibilityHidden(true)
    }
    // MARK: - Progress Bar
    private func progressBar(progress: Double) -> some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.ghostBorder)
                Capsule()
                    .fill(LinearGradient.ghostEnergy)
                    .frame(
                        width: geometry.size.width
                            * CGFloat(progress)
                    )
            }
        }
        .frame(height: 4)
    }
    // MARK: - Playback Controls
    private var playbackControls: some View {
        HStack(spacing: 10) {
            skipButton(previous: true)
            Button {
                music.togglePlayback()
            } label: {
                controlLabel(
                    music.isPlaying ? "PAUSE" : "PLAY MUSIC",
                    icon: music.isPlaying
                        ? "pause.fill"
                        : "play.fill"
                )
            }
            .buttonStyle(
                GhostButtonStyle(variant: .primary)
            )
            .accessibilityLabel(
                music.isPlaying ? "Pause" : "Play"
            )
            Button {
                music.restart()
            } label: {
                controlLabel(
                    "RESTART",
                    icon: "arrow.counterclockwise"
                )
            }
            .buttonStyle(
                GhostButtonStyle(variant: .secondary)
            )
            .accessibilityLabel("Play from Beginning")
            skipButton(previous: false)
        }
        .disabled(!music.isEnabled)
    }
    private func skipButton(previous: Bool) -> some View {
        Button {
            Task {
                if previous { await music.previousTrack() }
                else { await music.nextTrack() }
            }
        } label: {
            Image(systemName: previous ? "backward.end.fill" : "forward.end.fill")
                .frame(width: 44, height: 44)
                .foregroundStyle(Color.ghostMint)
        }
        .buttonStyle(.plain)
        .disabled(music.isLoading || music.tracks.count < 2)
        .accessibilityLabel(previous ? "Previous Track" : "Next Track")
    }
    private var trackList: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("TRACK LIST")
                .font(.caption.weight(.black))
                .foregroundStyle(Color.ghostMint)
            ForEach(music.tracks.indices, id: \.self) { index in
                Button {
                    Task { await music.selectTrack(index) }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: index == music.selectedIndex ? "waveform" : "music.note")
                        Text(music.tracks[index])
                        Spacer()
                        if index == music.selectedIndex {
                            Image(systemName: "checkmark.circle.fill")
                        }
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(index == music.selectedIndex ? Color.ghostMint : Color.titleColor)
                    .padding(12)
                    .frame(minHeight: 44)
                    .background(Color.ghostSurfaceElevated, in: .rect(cornerRadius: 10))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(index == music.selectedIndex ? .isSelected : [])
            }
        }
        .padding(16)
        .background(Color.ghostSurface, in: .rect(cornerRadius: 16))
        .disabled(music.isLoading)
    }
    private func controlLabel(
        _ title: LocalizedStringKey,
        icon: String
    ) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .bold))
            Text(title)
                .font(.caption.weight(.black))
                .tracking(1)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: 32)
    }
    // MARK: - Loading State
    private var loadingState: some View {
        VStack(spacing: 12) {
            ProgressView()
                .tint(.ghostMint)
            Text("Preparing music")
                .font(.caption)
                .foregroundStyle(Color.secondaryText)
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: 120)
    }
    // MARK: - Error State
    private var errorState: some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 30))
                .foregroundStyle(Color.healthColor)
            Text("Music could not be loaded")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.secondaryText)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: 120)
    }
    // MARK: - Time Formatting
    private func time(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite else {
            return "0:00"
        }
        let whole = Int(max(0, seconds))
        return "\(whole / 60):\(String(format: "%02d", whole % 60))"
    }
}
// MARK: - Music Settings
struct MusicSettingsControls: View {
    let music: GameMusic
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("AUDIO SETTINGS")
                .font(.caption.weight(.black))
                .tracking(2)
                .foregroundStyle(Color.ghostMint)
            musicToggle
            Rectangle()
                .fill(Color.ghostBorder)
                .frame(height: 1)
            volumeControls
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Color.ghostSurface,
            in: .rect(cornerRadius: 16)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(Color.ghostBorder)
                .allowsHitTesting(false)
        }
        .tint(.ghostMint)
    }
    // MARK: - Music Toggle
    private var musicToggle: some View {
        Toggle(
            isOn: Binding(
                get: { music.isEnabled },
                set: music.setEnabled
            )
        ) {
            Label(
                "Music",
                systemImage: "music.note"
            )
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.titleColor)
        }
    }
    // MARK: - Volume Controls
    private var volumeControls: some View {
        VStack(spacing: 12) {
            HStack {
                Label(
                    "Volume",
                    systemImage: "speaker.wave.2"
                )
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.titleColor)
                Spacer()
                Text(
                    music.volume,
                    format: .percent.precision(
                        .fractionLength(0)
                    )
                )
                .font(.subheadline.monospacedDigit().bold())
                .foregroundStyle(Color.ghostMint)
            }
            HStack(spacing: 12) {
                Image(systemName: "speaker.fill")
                    .foregroundStyle(Color.secondaryText)
                Slider(
                    value: Binding(
                        get: { music.volume },
                        set: music.setVolume
                    )
                )
                .accessibilityLabel("Music Volume")
                Image(systemName: "speaker.wave.3.fill")
                    .foregroundStyle(Color.secondaryText)
            }
        }
        .disabled(!music.isEnabled)
        .opacity(music.isEnabled ? 1 : 0.45)
    }
}
