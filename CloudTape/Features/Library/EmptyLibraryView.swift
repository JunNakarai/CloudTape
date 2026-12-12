import SwiftUI

struct EmptyLibraryView: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let state: LibraryState
    let chooseFolder: () -> Void
    let trySampleAudio: (() -> Void)?

    var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: systemImage)
        } description: {
            Text(description)
        } actions: {
            if showsFolderButton {
                Button(action: chooseFolder) {
                    Label(String(localized: "Choose Folder"), systemImage: "folder")
                        .frame(minHeight: 44)
                }
                .buttonStyle(.borderedProminent)

                if let trySampleAudio {
                    Button(action: trySampleAudio) {
                        Text(String(localized: "Try Sample Audio"))
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Color.accentColor)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var title: String {
        switch state {
        case .scanning:
            return String(localized: "Checking Your Library")
        case .emptyFolder:
            return String(localized: "No Music Found")
        case .syncing:
            return String(localized: "Syncing from iCloud")
        case .error:
            return String(localized: "Can’t Open Folder")
        case .noFolder, .ready:
            return String(localized: "One Tap to Shuffle")
        }
    }

    private var description: String {
        switch state {
        case .scanning:
            return String(localized: "Reading the audio files in your folder.")
        case .emptyFolder:
            return String(localized: "Choose a folder with music files such as MP3 or M4A.")
        case .syncing(let count):
            return String(localized: "Downloading from iCloud Drive (\(count)). Play your music when the download finishes.")
        case .error(let message):
            return message
        case .noFolder, .ready:
            if typeSize.isAccessibilitySize {
                return String(localized: "Choose a folder with your music.")
            }
            return String(localized: "Choose a music folder in iCloud Drive or Files. Next time, tap Shuffle to start with a random track.")
        }
    }

    private var systemImage: String {
        switch state {
        case .scanning:
            return "waveform"
        case .emptyFolder:
            return "folder"
        case .syncing:
            return "icloud.and.arrow.down"
        case .error:
            return "exclamationmark.icloud"
        case .noFolder, .ready:
            return "shuffle"
        }
    }

    private var showsFolderButton: Bool {
        state != .scanning
    }
}

#if DEBUG
#Preview("Empty Library") {
    EmptyLibraryView(
        state: .noFolder,
        chooseFolder: {},
        trySampleAudio: {}
    )
}

#Preview("Syncing Library") {
    EmptyLibraryView(
        state: .syncing(8),
        chooseFolder: {},
        trySampleAudio: {}
    )
}
#endif
