import SwiftUI
import UIKit

struct PlayerBar: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var player: AudioPlayer
    let isExpanded: Bool
    let expansionProgress: CGFloat
    let maximumExpandedHeight: CGFloat
    let toggleExpanded: () -> Void
    @Namespace private var artworkTransition
    @State private var collapsedSwipeOffset: CGFloat = 0

    var body: some View {
        VStack(spacing: isExpanded ? 20 : 10) {
            if isExpanded {
                dragHandle
            }

            if isExpanded {
                expandedContent
            } else {
                collapsedContent
            }
        }
        .tint(.primary)
        .padding(.horizontal, 16)
        .padding(.top, isExpanded ? 9 : 10)
        .padding(.bottom, isExpanded ? 22 : 12)
        .frame(maxWidth: .infinity)
        .frame(height: isExpanded ? min(maximumExpandedHeight, 620) : nil)
        .playerSurface(cornerRadius: 32 + 4 * expansionProgress)
        .accessibilityElement(children: .contain)
        .accessibilityHint(String(localized: "Swipe up to expand or down to collapse the player."))
    }

    private var sliderUpperBound: TimeInterval {
        guard player.duration.isFinite, player.duration > 0 else { return 1 }
        return player.duration
    }

    private var dragHandle: some View {
        Capsule()
            .fill(Color.secondary.opacity(0.5))
            .frame(width: 38, height: 4)
            .frame(width: 76, height: 44)
            .contentShape(Rectangle())
            .onTapGesture(perform: toggleExpanded)
            .padding(.vertical, -18)
            .accessibilityHidden(true)
    }

    private func playerArtwork(_ track: Track, size: CGFloat) -> some View {
        // Match the resizable artwork before applying the destination frame.
        ArtworkThumbnail(track: track, isCurrent: player.isPlaying, size: nil, contentMode: .fit)
            .matchedGeometryEffect(id: "cover", in: artworkTransition)
            .frame(width: isExpanded ? nil : size, height: size)
    }

    private var collapsedContent: some View {
        HStack(spacing: 12) {
            if let currentTrack = player.currentTrack {
                playerArtwork(currentTrack, size: 42)
            }

            VStack(alignment: .leading, spacing: 7) {
                Text(player.currentTrack?.title ?? String(localized: "Not Playing"))
                    .font(.headline)
                    .lineLimit(1)
                    .foregroundStyle(.primary)

                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 7) {
                        Text(formatTime(player.currentTime)).fixedSize()
                        collapsedProgressBar.frame(minWidth: 24)
                        Text(formatTime(player.duration)).fixedSize()
                    }
                    HStack {
                        Text(formatTime(player.currentTime)).fixedSize()
                        collapsedProgressBar
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Playback Position")
                .accessibilityValue("\(formatTime(player.currentTime)) / \(formatTime(player.duration))")
                .font(.caption.weight(.medium))
                .monospacedDigit()
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .minimumScaleFactor(0.75)
                .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                player.togglePlayPause()
            } label: {
                PlayerPlayPauseButton(isPlaying: player.isPlaying, size: 44)
            }
            .buttonStyle(.plain)
            .disabled(player.currentTrack == nil)
            .accessibilityLabel(player.isPlaying ? String(localized: "Pause") : String(localized: "Play"))
        }
        .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .offset(x: collapsedSwipeOffset)
        .gesture(collapsedSwipeGesture)
        .onTapGesture(perform: toggleExpanded)
        .animation(reduceMotion ? nil : .interactiveSpring(response: 0.24, dampingFraction: 0.82), value: collapsedSwipeOffset)
    }

    private var expandedContent: some View {
        VStack(spacing: maximumExpandedHeight < 520 ? 10 : 22) {
            Spacer(minLength: 0)

            // Reserve the full height of the controls before choosing the artwork size.
            ViewThatFits(in: .vertical) {
                trackDetails(artworkSize: 230)
                trackDetails(artworkSize: 112)
                trackDetails(artworkSize: nil)
            }

            progressSlider
                .fixedSize(horizontal: false, vertical: true)

            expandedTransportControls
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
    }

    private func trackDetails(artworkSize: CGFloat?) -> some View {
        VStack(spacing: 18) {
            if let artworkSize, let currentTrack = player.currentTrack {
                playerArtwork(currentTrack, size: artworkSize)
            }

            let lines = artworkSize == nil ? 1 : 2
            // Measure a stable Dynamic Type slot, then center the actual lines together.
            trackLabels(title: "Ag", subtitle: "Ag")
                .lineLimit(lines, reservesSpace: true)
                .hidden()
                .frame(maxWidth: .infinity)
                .overlay {
                    trackLabels(
                        title: player.currentTrack?.title ?? String(localized: "Not Playing"),
                        subtitle: player.currentTrack?.subtitle ?? String(localized: "Choose a track")
                    )
                    .lineLimit(lines)
                    .multilineTextAlignment(.center)
                }
        }
    }

    private func trackLabels(title: String, subtitle: String) -> some View {
        VStack(spacing: 6) {
            Text(title)
                .font(.title2.weight(.semibold))
                .foregroundStyle(.primary)

            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var progressSlider: some View {
        Group {
            if player.currentTrack != nil {
                VStack(spacing: 4) {
                    Slider(
                        value: Binding(
                            get: { min(player.currentTime, sliderUpperBound) },
                            set: { player.seek(to: $0) }
                        ),
                        in: 0...sliderUpperBound
                    )
                    .accessibilityLabel("Playback Position")
                    .accessibilityValue("\(formatTime(player.currentTime)) / \(formatTime(player.duration))")
                    HStack {
                        Text(formatTime(player.currentTime))
                        Spacer()
                        Text(formatTime(player.duration))
                    }
                    .font(.caption.weight(.medium))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                    .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var collapsedProgressBar: some View {
        GeometryReader { proxy in
            let progress = collapsedProgress
            Capsule()
                .fill(Color.secondary.opacity(0.25))
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(Color.primary)
                        .frame(width: proxy.size.width * progress)
                }
        }
        .frame(height: 4)
        .accessibilityHidden(true)
    }

    private var collapsedProgress: CGFloat {
        guard player.currentTrack != nil, sliderUpperBound > 0 else { return 0 }
        return min(max(player.currentTime / sliderUpperBound, 0), 1)
    }

    private var collapsedSwipeGesture: some Gesture {
        DragGesture(minimumDistance: 18)
            .onChanged { value in
                guard player.currentTrack != nil else { return }
                guard !reduceMotion, isMostlyHorizontal(value) else { return }
                collapsedSwipeOffset = max(min(value.translation.width * 0.18, 18), -18)
            }
            .onEnded { value in
                defer {
                    withAnimation(reduceMotion ? nil : .spring(response: 0.26, dampingFraction: 0.84)) {
                        collapsedSwipeOffset = 0
                    }
                }
                guard player.currentTrack != nil else { return }
                guard isMostlyHorizontal(value) else { return }

                if value.translation.width <= -60 {
                    player.next()
                    playSwipeFeedback()
                } else if value.translation.width >= 60 {
                    player.previous()
                    playSwipeFeedback()
                }
            }
    }

    private func isMostlyHorizontal(_ value: DragGesture.Value) -> Bool {
        abs(value.translation.width) > 60
            && abs(value.translation.width) > abs(value.translation.height) * 1.35
    }

    private func playSwipeFeedback() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    private var shuffleButton: some View {
        Button {
            toggleShuffleMode()
        } label: {
            Image(systemName: "shuffle")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(player.mode == .shuffled ? Color.accentColor : Color.primary)
                .background {
                    if player.mode == .shuffled {
                        Capsule().fill(Color.accentColor.opacity(0.15)).frame(width: 44, height: 36)
                    }
                }
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(player.currentTrack == nil)
        .sensoryFeedback(.selection, trigger: player.mode)
        .accessibilityLabel(String(localized: "Toggle Shuffle"))
        .accessibilityValue(player.mode == .shuffled ? String(localized: "On") : String(localized: "Off"))
    }

    private func toggleShuffleMode() {
        player.toggleShuffleMode()
    }

    private var expandedTransportControls: some View {
        HStack(spacing: 0) {
            // Balance the shuffle button so play stays centered even on narrow devices.
            Color.clear.frame(width: 44, height: 44)
            Spacer(minLength: 0)

            Button {
                player.previous()
            } label: {
                Image(systemName: "backward.fill")
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Previous Track")
            .disabled(player.currentTrack == nil)

            Spacer(minLength: 0)
            Button {
                player.togglePlayPause()
            } label: {
                PlayerPlayPauseButton(isPlaying: player.isPlaying, size: 58)
            }
            .accessibilityLabel(player.isPlaying ? String(localized: "Pause") : String(localized: "Play"))
            .disabled(player.currentTrack == nil)

            Spacer(minLength: 0)
            Button {
                player.next()
            } label: {
                Image(systemName: "forward.fill")
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Next Track")
            .disabled(player.currentTrack == nil)

            Spacer(minLength: 0)
            shuffleButton
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
    }
}

private struct PlayerPlayPauseButton: View {
    let isPlaying: Bool
    let size: CGFloat

    private var iconSize: CGFloat {
        max(size * 0.38, 17)
    }

    var body: some View {
        Image(systemName: isPlaying ? "pause.fill" : "play.fill")
            .font(.system(size: iconSize, weight: .bold))
            .foregroundStyle(.primary)
            .contentTransition(.symbolEffect(.replace))
            .frame(width: size, height: size)
            .background(.primary.opacity(0.10), in: Circle())
            .contentShape(Circle())
    }
}

private extension View {
    @ViewBuilder
    func playerSurface(cornerRadius: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if #available(iOS 26, *) {
            glassEffect(.regular, in: shape)
        } else {
            background(.regularMaterial, in: shape)
        }
    }
}

#if DEBUG
#Preview("Mini Player") {
    PlayerBar(
        isExpanded: false,
        expansionProgress: 0,
        maximumExpandedHeight: 560,
        toggleExpanded: {}
    )
    .environmentObject(PreviewSampleData.player())
    .padding()
}

#Preview("Full Player") {
    PlayerBar(
        isExpanded: true,
        expansionProgress: 1,
        maximumExpandedHeight: 560,
        toggleExpanded: {}
    )
    .environmentObject(PreviewSampleData.player())
    .padding()
}
#endif
