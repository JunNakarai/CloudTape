import AVFoundation
import MediaPlayer
import SwiftUI
import UIKit

@MainActor
final class AudioPlayer: ObservableObject {
    @Published private(set) var currentTrack: Track?
    @Published private(set) var isPlaying = false
    @Published private(set) var currentTime: TimeInterval = 0
    @Published private(set) var duration: TimeInterval = 0
    @Published private(set) var mode: PlaybackMode
    @Published var errorMessage: String?

    private var tracks: [Track] = []
    private var queue: [Track] = []
    private var history: [Track] = []
    private var currentIndex = 0
    private var selectionTask: Task<Void, Never>?
    private var player: AVPlayer?
    private var endObserver: NSObjectProtocol?
    private var failedObserver: NSObjectProtocol?
    private var timeObserver: Any?
    private let userDefaults: UserDefaults
    private let shuffleEnabledKey = "shuffleEnabled"
    private let lastTrackPathKey = "lastTrackPath"
    private let lastPlaybackPositionKey = "lastPlaybackPosition"

    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
        if let savedShuffle = userDefaults.object(forKey: shuffleEnabledKey) as? Bool {
            mode = savedShuffle ? .shuffled : .ordered
        } else {
            mode = .shuffled
            userDefaults.set(true, forKey: shuffleEnabledKey)
        }
        setupRemoteCommands()
    }

    deinit {
        selectionTask?.cancel()
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
        }
        if let failedObserver {
            NotificationCenter.default.removeObserver(failedObserver)
        }
        if let timeObserver {
            player?.removeTimeObserver(timeObserver)
        }
    }

    @discardableResult
    func configureSession() -> Bool {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
            return true
        } catch {
            errorMessage = String(localized: "Couldn’t start background playback. End any calls or other audio playback and try again.")
            return false
        }
    }

    func play(track: Track, in allTracks: [Track]) {
        cancelSelection()
        guard prepareForPlayback(track) else { return }
        tracks = allTracks
        history.removeAll()
        rebuildQueue(startingAt: track)
        playCurrent(autoPlay: true)
    }

    @discardableResult
    func playRandomTrack(in allTracks: [Track]) -> Bool {
        guard !allTracks.isEmpty else { return false }
        let favoritePaths = Set(userDefaults.stringArray(forKey: FavoritesStore.storageKey) ?? [])
        let preferred = allTracks.filter { favoritePaths.contains($0.url.standardizedFileURL.path) }
        guard let first = (preferred.isEmpty ? allTracks : preferred).randomElement() else { return false }
        let candidates = PlaybackQueueBuilder.queue(
            for: allTracks, startingAt: first, mode: .shuffled, favoritePaths: favoritePaths
        )
        selectPlayable(in: candidates, from: 0) { player, queue in
            player.tracks = allTracks
            player.history.removeAll()
            player.setShuffleEnabled(true)
            player.queue = queue
            player.currentIndex = 0
            player.playCurrent(autoPlay: true)
        }
        return true
    }

    // Keep the relative order of deferred tracks so newly downloaded favorites
    // get another chance before the next non-favorite.
    nonisolated static func playableIndex(
        in queue: [Track], from start: Int, availability: (URL) -> TrackAvailability
    ) -> (ready: Int?, pending: Int?) {
        var pending: Int?
        for index in queue.indices.dropFirst(start) {
            if Task.isCancelled { break }
            switch availability(queue[index].url) {
            case .ready: return (index, pending)
            case .downloading: pending = pending ?? index
            case .unavailable: continue
            }
        }
        return (nil, pending)
    }

    private func cancelSelection() {
        selectionTask?.cancel()
        selectionTask = nil
    }

    private func selectPlayable(
        in candidates: [Track], from start: Int, commit: @escaping (AudioPlayer, [Track]) -> Void
    ) {
        cancelSelection()
        // Reading provider metadata for a large offline library must not block taps.
        let lookup = Task.detached(priority: .userInitiated) {
            Self.playableIndex(in: candidates, from: start, availability: TrackAvailability.check)
        }
        selectionTask = Task { [weak self] in
            let result = await withTaskCancellationHandler {
                await lookup.value
            } onCancel: {
                lookup.cancel()
            }
            guard !Task.isCancelled, let self else { return }
            self.selectionTask = nil
            guard let index = result.ready else {
                if let pending = result.pending {
                    self.requestDownload(candidates[pending])
                } else {
                    self.errorMessage = String(localized: "No tracks are available. Check the file locations and sync status.")
                }
                return
            }
            var ordered = candidates
            if index != start {
                let track = ordered.remove(at: index)
                ordered.insert(track, at: start)
            }
            commit(self, ordered)
        }
    }

    func restoreLastPlayback(in allTracks: [Track]) {
        guard currentTrack == nil, selectionTask == nil else { return }
        guard let path = userDefaults.string(forKey: lastTrackPathKey) else { return }
        guard let track = allTracks.first(where: { $0.url.path == path }) else { return }

        guard TrackAvailability.check(track.url) == .ready else { return }
        tracks = allTracks
        rebuildQueue(startingAt: track)
        let position = userDefaults.double(forKey: lastPlaybackPositionKey)
        playCurrent(autoPlay: false)
        seek(to: position)
    }

    func togglePlayPause() {
        cancelSelection()
        guard player != nil else { return }
        if isPlaying {
            pause()
        } else {
            play()
        }
    }

    func seek(to seconds: TimeInterval) {
        cancelSelection()
        guard let player else { return }
        let safeSeconds = sanitizedTime(seconds)
        let target = CMTime(seconds: safeSeconds, preferredTimescale: 600)
        player.seek(to: target, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] _ in
            Task { @MainActor in
                guard self?.player === player else { return }
                self?.currentTime = safeSeconds
                self?.savePlaybackState()
                self?.updateNowPlaying()
            }
        }
    }

    func next() {
        cancelSelection()
        guard currentIndex + 1 < queue.count else { return }
        selectPlayable(in: queue, from: currentIndex + 1) { player, queue in
            if let currentTrack = player.currentTrack {
                player.history.append(currentTrack)
            }
            player.queue = queue
            player.currentIndex += 1
            player.playCurrent(autoPlay: true)
        }
    }

    func previous() {
        cancelSelection()
        guard !queue.isEmpty else { return }
        let index = history.last.flatMap { queue.firstIndex(of: $0) } ?? max(currentIndex - 1, 0)
        guard prepareForPlayback(queue[index]) else { return }
        _ = history.popLast()
        currentIndex = index
        playCurrent(autoPlay: true)
    }

    func toggleShuffleMode() {
        cancelSelection()
        setShuffleEnabled(mode == .ordered)
        if let currentTrack {
            rebuildQueue(startingAt: currentTrack)
        }
    }

    func persistCurrentPlaybackState() {
        savePlaybackState()
    }

    private func setShuffleEnabled(_ isEnabled: Bool) {
        mode = isEnabled ? .shuffled : .ordered
        userDefaults.set(isEnabled, forKey: shuffleEnabledKey)
    }

    private func rebuildQueue(startingAt track: Track) {
        queue = PlaybackQueueBuilder.queue(for: tracks, startingAt: track, mode: mode, favoritePaths: Set(userDefaults.stringArray(forKey: FavoritesStore.storageKey) ?? []))
        currentIndex = queue.firstIndex(of: track) ?? 0
    }

    private func playCurrent(autoPlay: Bool) {
        guard queue.indices.contains(currentIndex) else { return }
        let track = queue[currentIndex]
        currentTrack = track
        currentTime = 0
        savePlaybackState()

        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
        }
        if let failedObserver {
            NotificationCenter.default.removeObserver(failedObserver)
        }
        if let timeObserver {
            player?.removeTimeObserver(timeObserver)
            self.timeObserver = nil
        }

        let item = AVPlayerItem(url: track.url)
        player = AVPlayer(playerItem: item)
        duration = sanitizedDuration(track.duration)
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.player?.currentItem === item else { return }
                self.isPlaying = false
                self.updateNowPlaying()
                if self.selectionTask == nil { self.next() }
            }
        }
        failedObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemFailedToPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] notification in
            Task { @MainActor in
                guard self?.player?.currentItem === item else { return }
                self?.handlePlaybackFailure(notification: notification)
            }
        }
        timeObserver = player?.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.5, preferredTimescale: 600),
            queue: .main
        ) { [weak self] time in
            Task { @MainActor in
                guard let self, self.player?.currentItem === item else { return }
                self.currentTime = self.sanitizedTime(time.seconds)
                self.duration = self.sanitizedDuration(self.player?.currentItem?.duration.seconds ?? self.duration)
                self.savePlaybackState()
                self.updateNowPlaying()
            }
        }

        if autoPlay {
            play()
        } else {
            isPlaying = false
            updateNowPlaying()
        }
    }

    private func play() {
        guard let player else { return }
        guard configureSession() else { return }
        player.play()
        isPlaying = true
        updateNowPlaying()
    }

    private func pause() {
        cancelSelection()
        player?.pause()
        isPlaying = false
        updateNowPlaying()
    }

    private func setupRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                self?.cancelSelection()
                self?.play()
            }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.pause() }
            return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.next() }
            return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.previous() }
            return .success
        }
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else {
                return .commandFailed
            }
            Task { @MainActor in self?.seek(to: event.positionTime) }
            return .success
        }
    }

    private func prepareForPlayback(_ track: Track) -> Bool {
        switch TrackAvailability.check(track.url) {
        case .ready:
            return true
        case .downloading:
            requestDownload(track)
        case .unavailable:
            errorMessage = String(localized: "Couldn’t open this track. Check its location and iCloud Drive status.")
        }
        return false
    }

    private func requestDownload(_ track: Track) {
        do {
            try FileManager.default.startDownloadingUbiquitousItem(at: track.url)
            errorMessage = String(localized: "Downloading “\(track.title)” from iCloud. Try playing it again when the download finishes.")
        } catch {
            errorMessage = String(localized: "Couldn’t start the download. Check your connection and iCloud Drive status.")
        }
    }

    private func handlePlaybackFailure(notification: Notification) {
        pause()
        let error = notification.userInfo?[AVPlayerItemFailedToPlayToEndTimeErrorKey] as? Error
        if let error {
            failPlayback(String(localized: "Try another track or check whether this one opens in Files.\n\n\(error.localizedDescription)"))
        } else {
            failPlayback(String(localized: "Playback stopped. Choose another track."))
        }
    }

    private func failPlayback(_ message: String) {
        errorMessage = message
        isPlaying = false
        updateNowPlaying()
    }

    private func updateNowPlaying() {
        guard let currentTrack else { return }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: currentTrack.title,
            MPMediaItemPropertyAlbumTitle: currentTrack.subtitle,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime
        ]
        if duration > 0 {
            info[MPMediaItemPropertyPlaybackDuration] = duration
        }
        if let artist = currentTrack.artist {
            info[MPMediaItemPropertyArtist] = artist
        }
        if let artworkData = currentTrack.artworkData, let image = UIImage(data: artworkData) {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: image.size) { _ in
                image
            }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    private func savePlaybackState() {
        guard let currentTrack else { return }
        userDefaults.set(currentTrack.url.path, forKey: lastTrackPathKey)
        userDefaults.set(currentTime, forKey: lastPlaybackPositionKey)
    }

    private func sanitizedTime(_ seconds: TimeInterval) -> TimeInterval {
        guard seconds.isFinite, seconds > 0 else { return 0 }
        if duration > 0 {
            return min(seconds, duration)
        }
        return seconds
    }

    private func sanitizedDuration(_ seconds: TimeInterval?) -> TimeInterval {
        guard let seconds, seconds.isFinite, seconds > 0 else { return 0 }
        return seconds
    }

#if DEBUG
    func loadPreviewTrack(_ track: Track, in allTracks: [Track], isPlaying: Bool = true) {
        self.tracks = allTracks
        queue = PlaybackQueueBuilder.queue(for: allTracks, startingAt: track, mode: mode, favoritePaths: Set(userDefaults.stringArray(forKey: FavoritesStore.storageKey) ?? []))
        currentIndex = queue.firstIndex(of: track) ?? 0
        currentTrack = track
        currentTime = min(42, sanitizedDuration(track.duration) * 0.35)
        duration = sanitizedDuration(track.duration)
        self.isPlaying = isPlaying
        errorMessage = nil
    }
#endif
}
