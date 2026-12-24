import Combine
import Foundation

enum LoadState: Equatable {
    case idle
    case loading
    case loaded
    case failed(String)
}

/// In-memory library snapshot shared by the tabs. Each collection loads on
/// demand and is reused when switching tabs, avoiding repeat network requests
/// while keeping launch light for large libraries.
///
/// A Jellyfin server can expose several music libraries. The chosen library is
/// persisted per server/user and used as `ParentId` for every library query.
@MainActor
final class LibraryStore: ObservableObject {
    let client: JellyfinClient
    let userID: String

    @Published private(set) var albums: [MediaItem] = []
    @Published private(set) var recentAlbums: [MediaItem] = []
    @Published private(set) var artists: [MediaItem] = []
    @Published private(set) var songs: [MediaItem] = []

    @Published private(set) var albumsState: LoadState = .idle
    @Published private(set) var recentAlbumsState: LoadState = .idle
    @Published private(set) var artistsState: LoadState = .idle
    @Published private(set) var songsState: LoadState = .idle
    @Published var refreshError: String?

    @Published private(set) var libraries: [JellyfinLibrary] = []
    @Published private(set) var librariesState: LoadState = .idle
    @Published private(set) var selectedLibraryID: String?

    private let librarySelectionKey: String
    private var libraryGeneration = 0

    init(client: JellyfinClient, userID: String) {
        self.client = client
        self.userID = userID
        let selectionKey = "meteora.selectedLibrary.\(userID).\(client.baseURL.absoluteString)"
        self.librarySelectionKey = selectionKey
        self.selectedLibraryID = UserDefaults.standard.string(forKey: selectionKey)
    }

    var selectedLibrary: JellyfinLibrary? {
        libraries.first { $0.id == selectedLibraryID }
    }

    // MARK: - Libraries

    /// Loads the user's visible libraries (Jellyfin "views") and keeps only
    /// music libraries. If the saved selection is gone (or this is the first
    /// launch), the first music library is chosen.
    func loadLibraries(force: Bool = false) async {
        if librariesState == .loading { return }
        if librariesState == .loaded, !force { return }
        librariesState = .loading
        do {
            let views = try await client.libraries(userID: userID)
            guard !Task.isCancelled else {
                librariesState = .idle
                return
            }
            let musicLibraries = views.filter(\.isMusic)
            libraries = musicLibraries
            librariesState = .loaded
            applyLibrarySelection(musicLibraries)
        } catch {
            guard !Task.isCancelled else {
                librariesState = .idle
                return
            }
            librariesState = .failed(error.localizedDescription)
        }
    }

    private func applyLibrarySelection(_ libraries: [JellyfinLibrary]) {
        let current = selectedLibraryID
        let chosen = libraries.first { $0.id == current }?.id ?? libraries.first?.id
        guard chosen != current else { return }
        selectedLibraryID = chosen
        if let chosen {
            UserDefaults.standard.set(chosen, forKey: librarySelectionKey)
        } else {
            UserDefaults.standard.removeObject(forKey: librarySelectionKey)
        }
        libraryGeneration += 1
        clearCollections()
    }

    /// Switch to another music library. The old snapshot is dropped immediately
    /// so no data from the previous library can appear under the new name.
    /// The other tabs reload when they next appear.
    func selectLibrary(_ id: String) {
        guard id != selectedLibraryID, libraries.contains(where: { $0.id == id }) else { return }
        selectedLibraryID = id
        UserDefaults.standard.set(id, forKey: librarySelectionKey)
        libraryGeneration += 1
        clearCollections()
        Task { await loadRecentAlbums(force: true) }
    }

    private func clearCollections() {
        albums = []
        recentAlbums = []
        artists = []
        songs = []
        albumsState = .idle
        recentAlbumsState = .idle
        artistsState = .idle
        songsState = .idle
        refreshError = nil
    }

    // MARK: - Collections

    func loadAlbums(force: Bool = false) async {
        if albumsState == .loading { return }
        if albumsState == .loaded, !force { return }
        let generation = libraryGeneration
        if force { refreshError = nil }
        albumsState = .loading
        do {
            let loaded = try await client.albums(userID: userID, libraryID: selectedLibraryID)
            guard generation == libraryGeneration else { return }
            albums = loaded
            albumsState = .loaded
        } catch {
            guard generation == libraryGeneration else { return }
            finishWithError(error, hasData: !albums.isEmpty) { albumsState = $0 }
        }
    }

    func loadRecentAlbums(force: Bool = false) async {
        if recentAlbumsState == .loading { return }
        if recentAlbumsState == .loaded, !force { return }
        let generation = libraryGeneration
        recentAlbumsState = .loading
        do {
            let loaded = try await client.recentAlbums(userID: userID, libraryID: selectedLibraryID)
            guard generation == libraryGeneration else { return }
            recentAlbums = loaded
            recentAlbumsState = .loaded
        } catch {
            guard generation == libraryGeneration else { return }
            finishWithError(error, hasData: !recentAlbums.isEmpty) { recentAlbumsState = $0 }
        }
    }

    func loadArtists(force: Bool = false) async {
        if artistsState == .loading { return }
        if artistsState == .loaded, !force { return }
        let generation = libraryGeneration
        artistsState = .loading
        do {
            let loaded = try await client.artists(userID: userID, libraryID: selectedLibraryID)
            guard generation == libraryGeneration else { return }
            artists = loaded
            artistsState = .loaded
        } catch {
            guard generation == libraryGeneration else { return }
            finishWithError(error, hasData: !artists.isEmpty) { artistsState = $0 }
        }
    }

    func loadSongs(force: Bool = false) async {
        if songsState == .loading { return }
        if songsState == .loaded, !force { return }
        let generation = libraryGeneration
        songsState = .loading
        do {
            let loaded = try await client.songs(userID: userID, libraryID: selectedLibraryID)
            guard generation == libraryGeneration else { return }
            songs = loaded.sorted { lhs, rhs in
                let order = lhs.name.localizedCaseInsensitiveCompare(rhs.name)
                if order == .orderedSame { return lhs.id < rhs.id }
                return order == .orderedAscending
            }
            songsState = .loaded
        } catch {
            guard generation == libraryGeneration else { return }
            finishWithError(error, hasData: !songs.isEmpty) { songsState = $0 }
        }
    }

    /// Pull-to-refresh and Settings → Refresh Library. Only collections the
    /// user has already opened are reloaded.
    func refreshLoaded() async {
        let reloadAlbums = albumsState != .idle
        let reloadRecent = recentAlbumsState != .idle
        let reloadArtists = artistsState != .idle
        let reloadSongs = songsState != .idle
        refreshError = nil

        await withTaskGroup(of: Void.self) { group in
            if reloadAlbums {
                group.addTask { await self.loadAlbums(force: true) }
            }
            if reloadRecent {
                group.addTask { await self.loadRecentAlbums(force: true) }
            }
            if reloadArtists {
                group.addTask { await self.loadArtists(force: true) }
            }
            if reloadSongs {
                group.addTask { await self.loadSongs(force: true) }
            }
        }
    }

    func refreshHome() async {
        refreshError = nil
        await loadRecentAlbums(force: true)
    }

    private func finishWithError(
        _ error: Error,
        hasData: Bool,
        setState: (LoadState) -> Void
    ) {
        if Task.isCancelled {
            setState(hasData ? .loaded : .idle)
            return
        }
        if hasData {
            setState(.loaded)
            refreshError = error.localizedDescription
        } else {
            setState(.failed(error.localizedDescription))
        }
    }
}
