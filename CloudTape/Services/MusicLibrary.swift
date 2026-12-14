import Foundation
import UniformTypeIdentifiers

enum TrackAvailability {
    case ready, downloading, unavailable

    static func check(_ url: URL) -> Self {
        // The directory enumerator may have cached a pre-download resource value.
        var freshURL = url
        freshURL.removeAllCachedResourceValues()
        guard let values = try? freshURL.resourceValues(forKeys: [
            .isUbiquitousItemKey, .ubiquitousItemDownloadingStatusKey
        ]) else { return .unavailable }
        if values.isUbiquitousItem == true, values.ubiquitousItemDownloadingStatus == .notDownloaded {
            return .downloading
        }
        // A downloaded but not yet current version can still play offline.
        return FileManager.default.isReadableFile(atPath: freshURL.path) ? .ready : .unavailable
    }
}

@MainActor
final class MusicLibrary: ObservableObject {
    @Published private(set) var folderURL: URL?
    @Published private(set) var tracks: [Track] = []
    @Published private(set) var state: LibraryState = .noFolder
    @Published private(set) var pendingDownloadCount = 0
    @Published var errorMessage: String?

    private let bookmarkKey = "selectedMusicFolderBookmark"
    private let dateAddedStore = TrackDateAddedStore()
    private var accessedFolderURL: URL?
    private var scanTask: Task<Void, Never>?
    private let supportedExtensions: Set<String> = [
        "mp3", "m4a", "aac", "alac", "flac", "wav", "aiff", "aif", "m4b"
    ]

    deinit {
        scanTask?.cancel()
        accessedFolderURL?.stopAccessingSecurityScopedResource()
    }

    func restoreLastFolder() {
        guard let data = UserDefaults.standard.data(forKey: bookmarkKey) else { return }

        do {
            var stale = false
            let url = try URL(
                resolvingBookmarkData: data,
                options: [],
                relativeTo: nil,
                bookmarkDataIsStale: &stale
            )
            if stale {
                saveBookmark(for: url)
            }
            loadFolder(url)
        } catch {
            updateError(String(localized: "Choose your music folder again to restore access."))
        }
    }

    func loadFolder(_ url: URL) {
        let didAccess = url.startAccessingSecurityScopedResource()
        scanTask?.cancel()
        state = .scanning
        errorMessage = nil
        folderURL = url
        tracks = []
        pendingDownloadCount = 0

        if didAccess {
            accessedFolderURL?.stopAccessingSecurityScopedResource()
            accessedFolderURL = url
        }

        saveBookmark(for: url)

        scanTask = Task {
            do {
                let extensions = supportedExtensions
                let scan = try await Task.detached(priority: .userInitiated) {
                    try Self.audioFiles(in: url, supportedExtensions: extensions)
                }.value
                guard !Task.isCancelled, folderURL == url else { return }

                let datesAdded = dateAddedStore.datesAdded(for: scan.urls, fileDates: scan.datesAdded, fileCreationDates: scan.creationDates)
                tracks = scan.urls.map { Track.from(url: $0, root: url, dateAdded: datesAdded[$0]) }
                var delay = 3
                var pending = scan.pending
                var batch = tracks.filter { !pending.contains($0.url) }
                while !Task.isCancelled, folderURL == url {
                    if state == .scanning || pendingDownloadCount != pending.count {
                        pendingDownloadCount = pending.count
                        state = resolvedState(trackCount: tracks.count, pendingCount: pending.count)
                    }
                    if !batch.isEmpty {
                        let enriched = await Self.enrichedTracks(for: batch)
                        guard !Task.isCancelled, folderURL == url else { return }
                        let updates = Dictionary(uniqueKeysWithValues: enriched.map { ($0.url, $0) })
                        tracks = tracks.map { updates[$0.url] ?? $0 }
                    }
                    guard !pending.isEmpty else { break }
                    try await Task.sleep(for: .seconds(delay))
                    let remaining = pending
                    let completed = await Task.detached(priority: .utility) {
                        remaining.filter { TrackAvailability.check($0) != .downloading }
                    }.value
                    guard !Task.isCancelled, folderURL == url else { return }
                    delay = completed.isEmpty ? min(60, delay * 2) : 3
                    pending.subtract(completed)
                    batch = completed.isEmpty ? [] : tracks.filter { completed.contains($0.url) }
                }
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled, folderURL == url else { return }
                updateError(String(localized: "Check the folder location and permissions in Files, then choose it again."))
            }
        }
    }

    nonisolated private static func enrichedTracks(for tracks: [Track]) async -> [Track] {
        var enriched: [Track] = []
        for track in tracks {
            guard !Task.isCancelled else { break }
            let metadata = await Track.metadata(for: track.url)
            enriched.append(track.withMetadata(
                title: metadata.title,
                artist: metadata.artist,
                album: metadata.album,
                duration: metadata.duration,
                artworkData: metadata.artworkData
            ))
        }
        return enriched
    }

    nonisolated private static func audioFiles(
        in folder: URL,
        supportedExtensions: Set<String>
    ) throws -> (urls: [URL], datesAdded: [URL: Date], creationDates: [URL: Date], pending: Set<URL>) {
        try Task.checkCancellation()
        guard let enumerator = FileManager.default.enumerator(
            at: folder,
            includingPropertiesForKeys: [
                .isRegularFileKey,
                .isUbiquitousItemKey,
                .localizedNameKey,
                .addedToDirectoryDateKey,
                .creationDateKey,
                .ubiquitousItemDownloadingStatusKey
            ],
            options: [.skipsHiddenFiles]
        ) else {
            return ([], [:], [:], [])
        }

        var urls: [URL] = []
        var datesAdded: [URL: Date] = [:]
        var creationDates: [URL: Date] = [:]
        var pending: Set<URL> = []
        for case let fileURL as URL in enumerator {
            try Task.checkCancellation()
            let resource = try fileURL.resourceValues(forKeys: [
                .isRegularFileKey,
                .isUbiquitousItemKey,
                .ubiquitousItemDownloadingStatusKey
            ])
            guard resource.isRegularFile == true else { continue }
            guard supportedExtensions.contains(fileURL.pathExtension.lowercased()) else { continue }
            if requestDownloadIfNeeded(fileURL, resourceValues: resource) {
                pending.insert(fileURL)
            }
            let fileDates = TrackFileDates.read(from: fileURL)
            datesAdded[fileURL] = fileDates.preferredAdditionDate
            creationDates[fileURL] = fileDates.creationDate
            urls.append(fileURL)
        }

        return (urls.sorted {
            $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending
        }, datesAdded, creationDates, pending)
    }

    private func saveBookmark(for url: URL) {
        do {
            let data = try url.bookmarkData(
                options: [],
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            )
            UserDefaults.standard.set(data, forKey: bookmarkKey)
        } catch {
            errorMessage = String(localized: "Choose the folder again to let CloudTape reopen it next time.")
        }
    }

    nonisolated private static func requestDownloadIfNeeded(_ url: URL, resourceValues values: URLResourceValues) -> Bool {
        do {
            guard values.isUbiquitousItem == true else { return false }
            guard values.ubiquitousItemDownloadingStatus == .notDownloaded else { return false }
            try FileManager.default.startDownloadingUbiquitousItem(at: url)
            return true
        } catch {
            return false
        }
    }

    private func resolvedState(trackCount: Int, pendingCount: Int) -> LibraryState {
        if trackCount == 0 {
            return .emptyFolder
        }
        if pendingCount > 0 {
            return .syncing(pendingCount)
        }
        return .ready
    }

    private func updateError(_ message: String) {
        state = .error(message)
    }

#if DEBUG
    func loadPreview(tracks: [Track], state: LibraryState = .ready) {
        scanTask?.cancel()
        folderURL = URL(fileURLWithPath: "/CloudTape Preview", isDirectory: true)
        self.tracks = tracks
        self.state = state
        pendingDownloadCount = 0
        errorMessage = nil
    }
#endif
}

enum LibraryState: Equatable {
    case noFolder
    case scanning
    case ready
    case emptyFolder
    case syncing(Int)
    case error(String)
}
