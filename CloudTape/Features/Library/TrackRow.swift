import SwiftUI

struct TrackRow: View {
    let track: Track
    let isCurrent: Bool

    var body: some View {
        HStack(spacing: 12) {
            ArtworkThumbnail(track: track, isCurrent: isCurrent, size: 42)

            VStack(alignment: .leading, spacing: 3) {
                Text(track.title)
                    .lineLimit(1)
                    .fontWeight(isCurrent ? .semibold : .regular)
                    .foregroundStyle(.primary)
                HStack(spacing: 4) {
                    Text(track.subtitle)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    if let duration = track.duration, duration > 0 {
                        Text(formatTime(duration))
                            .monospacedDigit()
                            .layoutPriority(1)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

#if DEBUG
#Preview("Track Row") {
    List {
        TrackRow(track: PreviewSampleData.currentTrack, isCurrent: true)
        TrackRow(track: PreviewSampleData.tracks[1], isCurrent: false)
    }
    .listStyle(.plain)
}
#endif
