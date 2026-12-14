import SwiftUI
import UniformTypeIdentifiers

struct LibraryView: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var library: MusicLibrary
    @EnvironmentObject private var player: AudioPlayer
    @AppStorage(AppSettingsKey.restoreLastPlayback) private var restoreLastPlayback = false
    @AppStorage(AppSettingsKey.librarySortOrder) private var sortOrder = LibrarySortOrder.filename
    @AppStorage("didShowFavoriteHint") private var didShowFavoriteHint = false
    @State private var showFavoriteHint = false
    @StateObject private var favorites = FavoritesStore()
    @StateObject private var supportStore = SupportDevelopmentStore()
    @State private var isImportingFolder = false
    @State private var isSettingsPresented = false
    @State private var isSupportPresented = false
    @State private var isSearchPresented = false
    @State private var searchText = ""
    @Namespace private var searchGlass
    @FocusState private var searchFocused: Bool
    @State private var orderedTracks: [Track] = []
    @State private var displayedTracks: [Track] = []
    @State private var isPlayerExpanded = false
    @State private var playerDragTranslation: CGFloat = 0
    @State private var playbackMessage: String?
    @State private var informationMessage: String?
    @State private var didRestoreLastPlayback = false
#if DEBUG
    @State private var didStartDemoPlayback = false
    @State private var didShowDemoSearch = false
#endif

    var body: some View {
        NavigationStack {
            GeometryReader { geometry in
                let visibleTracks = displayedTracks
                ZStack(alignment: .bottom) {
                    libraryContent(tracks: visibleTracks, reserveControls: typeSize.isAccessibilitySize && !isPlayerExpanded && geometry.size.height > 440)
                        .blur(radius: reduceMotion ? 0 : 8 * playerExpansionProgress)
                        .opacity(showSearchPrompt ? 0 : 1)
                        .animation(searchFade, value: showSearchPrompt)
                        .accessibilityHidden(isPlayerExpanded || showSearchPrompt)
                        .allowsHitTesting(!isPlayerExpanded && !showSearchPrompt)

                    VStack(spacing: 8) {
                        Text("Search your music").font(.title2.bold())
                        Text("Find songs by title, artist, or album.")
                            .foregroundStyle(.secondary)
                    }
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                    .padding(.bottom, player.currentTrack == nil ? 0 : 96)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .opacity(showSearchPrompt ? 1 : 0)
                    .animation(searchFade, value: showSearchPrompt)
                    .accessibilityHidden(!showSearchPrompt || isPlayerExpanded)
                    .allowsHitTesting(false)

                    Color.black
                        .opacity(0.18 * playerExpansionProgress)
                        .ignoresSafeArea()
                        .allowsHitTesting(isPlayerExpanded)

                    VStack(alignment: .trailing, spacing: 18) {
                        floatingPlaybackButton(tracks: visibleTracks)
                            .opacity(showSearchPrompt ? 0 : 1)
                            .allowsHitTesting(!showSearchPrompt)
                            .accessibilityHidden(showSearchPrompt)
                            .animation(searchFade, value: showSearchPrompt)
                            .padding(.trailing, 24)
                            .padding(.bottom, player.currentTrack == nil ? 28 : 0)
                            .animation(reduceMotion ? nil : .smooth(duration: 0.24), value: player.currentTrack != nil)

                        if player.currentTrack != nil {
                            PlayerBar(
                                isExpanded: isPlayerExpanded,
                                expansionProgress: playerExpansionProgress,
                                maximumExpandedHeight: max(420, geometry.size.height - 110),
                                toggleExpanded: togglePlayerExpansion
                            )
                            .environmentObject(player)
                            .onChange(of: isPlayerExpanded) { if isPlayerExpanded { searchFocused = false } }
                            .padding(.horizontal, 16)
                            .padding(.bottom, 12)
                            .offset(y: playerCardOffset)
                            .scaleEffect(playerCardScale, anchor: .bottom)
                            .simultaneousGesture(playerDragGesture)
                            .animation(playerAnimation, value: isPlayerExpanded)
                            .animation(reduceMotion ? nil : .interactiveSpring(response: 0.14, dampingFraction: 0.9), value: playerDragTranslation)
                            .accessibilityAction(named: Text(isPlayerExpanded ? String(localized: "Show Mini Player") : String(localized: "Show Now Playing"))) {
                                togglePlayerExpansion()
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
            .sensoryFeedback(.selection, trigger: favorites.paths)
            .onChange(of: sortOrder) { refreshOrder() }
            .onChange(of: favorites.paths) { refreshOrder() }
            .onChange(of: searchQuery) { refreshResults() }
            .onReceive(library.$tracks) { tracks in
                refreshOrder(tracks)
                restorePlaybackIfNeeded(from: tracks)
#if DEBUG
                startDemoPlaybackIfNeeded(from: tracks)
                showDemoSearchIfNeeded(from: tracks)
#endif
            }
            .navigationTitle(isSearchPresented ? "" : "CloudTape")
            .navigationBarTitleDisplayMode(isSearchPresented ? .inline : .large)
            .toolbar(isSearchPresented ? .hidden : .automatic, for: .navigationBar)
            .fileImporter(
                isPresented: $isImportingFolder,
                allowedContentTypes: [.folder],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    if let url = urls.first {
                        library.loadFolder(url)
                    }
                case .failure(let error):
                    guard (error as? CocoaError)?.code != .userCancelled else { return }
                    library.errorMessage = String(localized: "Check that the folder opens in Files, then choose it again.")
                }
            }
            .alert(String(localized: "Check Your Folder"), isPresented: Binding(
                get: { library.errorMessage != nil },
                set: { if !$0 { library.errorMessage = nil } }
            )) {
                Button(String(localized: "Choose Folder Again")) { isImportingFolder = true }
                Button(String(localized: "Close"), role: .cancel) {}
            } message: {
                Text(library.errorMessage ?? "")
            }
            .alert(String(localized: "Can’t Play Audio"), isPresented: Binding(
                get: { playbackMessage != nil || player.errorMessage != nil },
                set: {
                    if !$0 {
                        playbackMessage = nil
                        player.errorMessage = nil
                    }
                }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(playbackMessage ?? player.errorMessage ?? "")
            }
            .alert("CloudTape", isPresented: Binding(
                get: { informationMessage != nil },
                set: { if !$0 { informationMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(informationMessage ?? "")
            }
            .sheet(isPresented: $isSettingsPresented) {
                SettingsView()
            }
            .sheet(isPresented: $isSupportPresented) {
                SupportDevelopmentView(store: supportStore)
            }
        }
        // Keep the search glass anchored while the system navigation title collapses.
        .overlay(alignment: .topTrailing) { libraryHeader }
    }

    @ViewBuilder
    private func libraryContent(tracks: [Track], reserveControls: Bool) -> some View {
        if library.tracks.isEmpty || library.state == .scanning {
            EmptyLibraryView(
                state: library.state,
                chooseFolder: {
                    isImportingFolder = true
                },
                trySampleAudio: playSampleAudio
            )
        } else {
            List {
                if case .syncing(let count) = library.state {
                    syncingRow(count: count)
                }

                if tracks.isEmpty {
                    noSearchResultsRow
                } else {
                    ForEach(tracks) { track in
                        HStack(spacing: 8) {
                            Button {
                                player.play(track: track, in: tracks)
                            } label: {
                                TrackRow(track: track, isCurrent: player.currentTrack?.id == track.id)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            Button {
                                favorites.toggle(track)
                                if favorites.contains(track), !didShowFavoriteHint {
                                    didShowFavoriteHint = true
                                    showFavoriteHint = true
                                } else if favorites.paths.isEmpty {
                                    showFavoriteHint = false
                                }
                            } label: {
                                Image(systemName: favorites.contains(track) ? "heart.fill" : "heart")
                                    .foregroundStyle(favorites.contains(track) ? Color.pink : Color.secondary)
                                    .frame(width: 44, height: 44)
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel(favorites.contains(track) ? String(localized: "Remove from Favorites: \(track.title)") : String(localized: "Add to Favorites: \(track.title)"))
                            .accessibilityValue(favorites.contains(track) ? String(localized: "Favorite") : String(localized: "Not a Favorite"))
                        }
                    }
                }
            }
            .listStyle(.plain)
            .safeAreaInset(edge: .top, spacing: 0) {
                VStack(spacing: 0) {
                    if isSearchPresented {
                        // The search overlay replaces the navigation bar.
                        Color.clear.frame(height: 58).allowsHitTesting(false)
                    }
                    if showFavoriteHint {
                        favoriteHint
                    }
                }
            }
            .safeAreaPadding(.bottom, reserveControls ? 12 : contentBottomPadding)
            .padding(.bottom, reserveControls ? contentBottomPadding : 0)
        }
    }

    private var contentBottomPadding: CGFloat {
        if typeSize.isAccessibilitySize { return player.currentTrack == nil ? 112 : 228 }
        return player.currentTrack == nil ? 108 : 168
    }

    private var favoriteHint: some View {
        let message = String(localized: "Shuffle plays your favorites in random order first, then shuffles the remaining tracks.")
        return HStack(spacing: 12) {
            Image(systemName: "heart.fill")
                .foregroundStyle(.pink)
                .accessibilityHidden(true)
            Text(message)
                .font(.subheadline)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                showFavoriteHint = false
            } label: {
                Image(systemName: "xmark")
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(String(localized: "Dismiss Hint"))
        }
        .padding(.leading, 16)
        .padding(.vertical, 8)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
        .padding(.horizontal, 16)
        .task {
            AccessibilityNotification.Announcement(message).post()
            try? await Task.sleep(for: .seconds(7))
            guard !Task.isCancelled else { return }
            showFavoriteHint = false
        }
    }

    @ViewBuilder
    private func floatingPlaybackButton(tracks: [Track]) -> some View {
        if !tracks.isEmpty && library.state != .scanning && !isPlayerExpanded {
            let compact = player.currentTrack != nil
            Button {
                playRandomTrack(in: tracks)
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "shuffle")
                        .font(.system(size: compact ? 20 : 21, weight: .bold))
                    if !compact {
                        Text(String(localized: "Shuffle"))
                            .font(.headline)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                }
                .padding(.horizontal, compact ? 0 : 8)
                .frame(minWidth: compact ? 36 : 24, minHeight: 40)
                .clipped()
                .contentShape(Capsule())
            }
            .shuffleButtonStyle(compact: compact)
            .geometryGroup()
            .accessibilityLabel(searchQuery.isEmpty ? String(localized: "Shuffle") : String(localized: "Shuffle Search Results"))
            .transition(.scale(scale: 0.82, anchor: .bottomTrailing).combined(with: .opacity))
        }
    }

    private var libraryMenu: some View {
        Menu {
            Button {
                isImportingFolder = true
            } label: {
                Label(library.folderURL == nil ? String(localized: "Choose Folder") : String(localized: "Change Folder"), systemImage: "folder")
            }

            Menu {
                Picker(String(localized: "Sort By"), selection: $sortOrder) {
                    ForEach(LibrarySortOrder.allCases) { order in
                        Text(order.title).tag(order)
                    }
                }
            } label: {
                Label(String(localized: "Sort By"), systemImage: "arrow.up.arrow.down")
            }

            Divider()

            Button {
                isSupportPresented = true
            } label: {
                Label(String(localized: "Leave a Tip"), systemImage: "cup.and.saucer")
            }

            Button {
                isSettingsPresented = true
            } label: {
                Label(String(localized: "Settings"), systemImage: "gearshape")
            }

            Button {
                informationMessage = String(localized: "CloudTape plays music from your own folder. Tap Shuffle to start with a random track.")
            } label: {
                Label(String(localized: "About CloudTape"), systemImage: "info.circle")
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.headline)
                .frame(width: 44, height: 44)
        }
        .accessibilityLabel(String(localized: "Library Menu"))
    }

    private var showSearchPrompt: Bool {
        isSearchPresented && searchQuery.isEmpty
    }

    private var searchFade: Animation? {
        reduceMotion ? nil : .easeInOut(duration: 0.18)
    }

    private var libraryHeader: some View {
        ZStack(alignment: .trailing) {
            if #available(iOS 26, *) {
                GlassEffectContainer(spacing: 8) {
                    searchControls
                }
            } else {
                searchControls
            }
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .animation(reduceMotion ? nil : .spring(duration: 0.32, bounce: 0.08), value: isSearchPresented)
    }

    private func presentSearch() {
        collapsePlayerForSearch()
        isSearchPresented = true
    }

    private func collapsePlayerForSearch() {
        guard isPlayerExpanded || playerDragTranslation != 0 else { return }
        withAnimation(playerAnimation) {
            isPlayerExpanded = false
            playerDragTranslation = 0
        }
    }

    private var searchControls: some View {
        HStack(spacing: 8) {
            if isSearchPresented {
                searchField
                    .searchSurface("library", in: searchGlass)
                    .transition(.blurReplace)
                closeSearchButton
                    .searchSurface("close", in: searchGlass)
                    .transition(.scale.combined(with: .opacity))
            } else {
                HStack(spacing: 0) {
                    Button {
                        presentSearch()
                    } label: {
                        Image(systemName: "magnifyingglass")
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel(String(localized: "Search"))

                    libraryMenu
                }
                .font(.title3)
                .searchSurface("library", in: searchGlass)
                .transition(.blurReplace)
            }
        }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            TextField("Search CloudTape", text: $searchText)
                .focused($searchFocused)
                .onChange(of: searchFocused) {
                    if searchFocused { collapsePlayerForSearch() }
                }
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .onSubmit { searchFocused = false }
                .task {
                    if !reduceMotion {
                        try? await Task.sleep(for: .milliseconds(190))
                    }
                    guard !Task.isCancelled, isSearchPresented, !isPlayerExpanded else { return }
                    searchFocused = true
                }
            if !searchText.isEmpty {
                Button {
                    searchText = ""
                    searchFocused = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("Clear Search")
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, searchText.isEmpty ? 14 : 0)
        .frame(minHeight: 46)
    }

    private var closeSearchButton: some View {
        Button {
            searchFocused = false
            searchText = ""
            isSearchPresented = false
        } label: {
            Image(systemName: "xmark")
                .font(.body.weight(.medium))
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .accessibilityLabel("Close")
    }

    private var searchQuery: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // Playback progress and drag gestures must not sort or filter the library.
    private func refreshOrder(_ tracks: [Track]? = nil) {
        orderedTracks = favorites.favoritesFirst(sortOrder.sorted(tracks ?? library.tracks))
        refreshResults()
    }

    private func refreshResults() {
        let query = searchQuery
        displayedTracks = query.isEmpty ? orderedTracks : orderedTracks.filter { $0.matchesSearch(query) }
    }

    private var noSearchResultsRow: some View {
        ContentUnavailableView {
            Label(String(localized: "No Results"), systemImage: "magnifyingglass")
        } description: {
            Text(String(localized: "Try a different search."))
        }
        .frame(maxWidth: .infinity, minHeight: 260)
        .listRowSeparator(.hidden)
    }

    private func syncingRow(count: Int) -> some View {
        StatusRow(
            message: String(localized: "Syncing from iCloud (\(count))"),
            systemImage: "icloud.and.arrow.down"
        )
    }

    private var playerAnimation: Animation? {
        reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.9)
    }

    private var playerExpansionProgress: CGFloat {
        let distance: CGFloat = 220
        if isPlayerExpanded {
            return 1 - min(max(playerDragTranslation / distance, 0), 1)
        }
        return min(max(-playerDragTranslation / distance, 0), 1)
    }

    private var playerCardOffset: CGFloat {
        if isPlayerExpanded {
            return min(max(playerDragTranslation, 0), 260)
        }
        return max(min(playerDragTranslation * 0.55, 0), -140)
    }

    private var playerCardScale: CGFloat {
        if reduceMotion { return 1 }
        if isPlayerExpanded {
            return 1 - min(max(playerDragTranslation / 620, 0), 0.045)
        }
        return 1 + playerExpansionProgress * 0.018
    }

    private var playerDragGesture: some Gesture {
        DragGesture(minimumDistance: 18)
            .onChanged { value in
                guard player.currentTrack != nil else { return }
                guard isMostlyVertical(value) else { return }
                if !reduceMotion { playerDragTranslation = value.translation.height }
            }
            .onEnded { value in
                guard player.currentTrack != nil else { return }
                defer {
                    withAnimation(playerAnimation) {
                        playerDragTranslation = 0
                    }
                }
                guard isMostlyVertical(value) else { return }

                let translation = value.translation.height
                let predicted = value.predictedEndTranslation.height
                withAnimation(playerAnimation) {
                    if isPlayerExpanded {
                        if translation > 90 || predicted > 190 {
                            isPlayerExpanded = false
                        }
                    } else if translation < -80 || predicted < -170 {
                        isPlayerExpanded = true
                    }
                }
            }
    }

    private func isMostlyVertical(_ value: DragGesture.Value) -> Bool {
        abs(value.translation.height) > abs(value.translation.width) * 1.25
    }

    private func togglePlayerExpansion() {
        guard player.currentTrack != nil else { return }
        withAnimation(playerAnimation) {
            isPlayerExpanded.toggle()
            playerDragTranslation = 0
        }
    }

    @discardableResult
    private func playRandomTrack(in tracks: [Track]) -> Bool {
        guard player.playRandomTrack(in: tracks) else {
            guard player.errorMessage == nil else { return false }
            playbackMessage = String(localized: "No tracks are available to play.")
            return false
        }
        return true
    }

    private func restorePlaybackIfNeeded(from tracks: [Track]) {
        guard restoreLastPlayback else { return }
        guard !didRestoreLastPlayback, !tracks.isEmpty else { return }
        didRestoreLastPlayback = true
        player.restoreLastPlayback(in: orderedTracks)
    }

    private func playSampleAudio() {
        guard let url = Bundle.main.url(forResource: "CloudTape-Demo-Audio", withExtension: "m4a") else {
            playbackMessage = String(localized: "Couldn’t load the sample track.")
            return
        }

        let track = Track(
            id: url,
            url: url,
            title: "CloudTape Demo Audio",
            subtitle: "App Review Demo",
            artist: "CloudTape",
            album: "App Review Demo",
            duration: 10,
            artworkData: nil
        )
        player.play(track: track, in: [track])
    }

#if DEBUG
    private func startDemoPlaybackIfNeeded(from tracks: [Track]) {
        guard DemoLaunchOptions.current.autoplay else { return }
        guard !didStartDemoPlayback, !tracks.isEmpty else { return }
        guard tracks.contains(where: { $0.artworkData != nil }) else { return }

        didStartDemoPlayback = true
        if playRandomTrack(in: displayedTracks), DemoLaunchOptions.current.expandPlayer {
            isPlayerExpanded = true
        }
    }

    private func showDemoSearchIfNeeded(from tracks: [Track]) {
        guard DemoLaunchOptions.current.showSearch else { return }
        guard !didShowDemoSearch, !tracks.isEmpty else { return }

        didShowDemoSearch = true
        presentSearch()
        searchText = DemoLaunchOptions.current.searchQuery
    }
#endif
}

#if DEBUG
#Preview("Library With Mini Player") {
    LibraryView()
        .environmentObject(PreviewSampleData.library())
        .environmentObject(PreviewSampleData.player())
}

#Preview("Library Empty") {
    LibraryView()
        .environmentObject(MusicLibrary())
        .environmentObject(AudioPlayer(userDefaults: UserDefaults(suiteName: "CloudTapePreviewEmpty") ?? .standard))
}
#endif

private extension View {
    @ViewBuilder
    func shuffleButtonStyle(compact: Bool) -> some View {
        if #available(iOS 26, *) {
            buttonStyle(.glassProminent)
                .buttonBorderShape(compact ? .circle : .capsule)
                .tint(Color.accentColor)
        } else {
            buttonStyle(.borderedProminent)
                .buttonBorderShape(compact ? .circle : .capsule)
                .controlSize(.large)
        }
    }

    @ViewBuilder
    func searchSurface(_ id: String, in namespace: Namespace.ID) -> some View {
        if #available(iOS 26, *) {
            glassEffect(.regular.interactive(), in: Capsule())
                .glassEffectID(id, in: namespace)
        } else {
            background(.regularMaterial, in: Capsule())
        }
    }
}
