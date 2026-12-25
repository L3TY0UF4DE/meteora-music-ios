import SwiftUI

struct ArtistsView: View {
    let client: JellyfinClient

    @EnvironmentObject private var library: LibraryStore

    var body: some View {
        Group {
            if library.artists.isEmpty {
                switch library.artistsState {
                case .idle, .loading:
                    LoadingStateView(title: "Loading artists…")
                case .failed(let message):
                    StateView(
                        symbol: "wifi.exclamationmark",
                        title: "Can't Load Artists",
                        message: message,
                        actionTitle: "Try Again"
                    ) {
                        Task { await library.loadArtists(force: true) }
                    }
                case .loaded:
                    StateView(
                        symbol: "music.mic",
                        title: "No artists yet",
                        message: "No artists were found in your Jellyfin library."
                    )
                }
            } else {
                artistGrid
            }
        }
        .background(AppBackground())
        .navigationTitle("Artists")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                SettingsToolbarLink()
            }
        }
        .task {
            async let artists: Void = library.loadArtists()
            async let albums: Void = library.loadAlbums()
            _ = await (artists, albums)
        }
    }

    private var artistGrid: some View {
        let counts = albumCountsByArtist
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 6) {
                    Image(systemName: "music.mic")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Theme.accentBright)
                    Text("\(library.artists.count) \(library.artists.count == 1 ? "artist" : "artists")")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                }

                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: 14),
                        GridItem(.flexible(), spacing: 14)
                    ],
                    spacing: 14
                ) {
                    ForEach(library.artists) { artist in
                        NavigationLink {
                            ArtistDetailView(artist: artist, client: client)
                        } label: {
                            ArtistCard(
                                artist: artist,
                                client: client,
                                albumCount: counts[artist.name.lowercased()]
                            )
                        }
                        .buttonStyle(PressableCardButtonStyle())
                    }
                }
                MiniPlayerBottomSpacer()
            }
            .padding(.horizontal, 20)
            .padding(.top, 2)
            .padding(.bottom, 30)
        }
        .refreshable { await library.loadArtists(force: true) }
    }

    private var albumCountsByArtist: [String: Int] {
        guard library.albumsState == .loaded else { return [:] }
        var counts: [String: Int] = [:]
        for album in library.albums {
            guard let artist = album.artistLine?.lowercased(), !artist.isEmpty else { continue }
            counts[artist, default: 0] += 1
        }
        return counts
    }
}

private struct ArtistCard: View {
    let artist: MediaItem
    let client: JellyfinClient?
    let albumCount: Int?

    var body: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Theme.accent.opacity(0.28), .clear],
                            center: .center,
                            startRadius: 8,
                            endRadius: 72
                        )
                    )
                    .frame(width: 128, height: 128)

                ArtworkView(
                    url: client?.imageURL(itemID: artist.id, maxHeight: 420),
                    size: 92,
                    cornerRadius: 46,
                    symbol: "music.mic"
                )
                .shadow(color: .black.opacity(0.35), radius: 12, y: 6)
            }
            .frame(height: 102)

            Text(artist.name)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)

            Text(albumCountText)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(Theme.textTertiary)
                .lineLimit(1)
        }
        .padding(.horizontal, 12)
        .padding(.top, 10)
        .padding(.bottom, 14)
        .frame(maxWidth: .infinity)
        .cardSurface(radius: 24)
        .contentShape(Rectangle())
    }

    private var albumCountText: String {
        guard let albumCount else { return "Artist" }
        return "\(albumCount) \(albumCount == 1 ? "album" : "albums")"
    }
}

struct ArtistDetailView: View {
    let artist: MediaItem
    let client: JellyfinClient

    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: AudioPlayer
    @EnvironmentObject private var navigation: AppNavigation

    private var albums: [MediaItem] {
        library.albums.filter {
            $0.artistLine?.caseInsensitiveCompare(artist.name) == .orderedSame
        }
    }

    private var songs: [MediaItem] {
        library.songs.filter { $0.isByArtist(named: artist.name) }
    }

    private var isLoading: Bool {
        (library.albumsState == .loading || library.songsState == .loading)
            && albums.isEmpty && songs.isEmpty
    }

    private var failedMessage: String? {
        guard albums.isEmpty, songs.isEmpty else { return nil }
        if case .failed(let message) = library.songsState { return message }
        if case .failed(let message) = library.albumsState { return message }
        return nil
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 24) {
                hero

                if isLoading {
                    ProgressView()
                        .controlSize(.large)
                        .tint(Theme.accentBright)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 44)
                } else if let failedMessage {
                    StateView(
                        symbol: "wifi.exclamationmark",
                        title: "Can't Load Artist",
                        message: failedMessage,
                        actionTitle: "Try Again"
                    ) {
                        Task { await reload() }
                    }
                    .frame(minHeight: 230)
                } else if albums.isEmpty && songs.isEmpty {
                    StateView(
                        symbol: "music.note",
                        title: "No music yet",
                        message: "No albums or songs were found for \(artist.name)."
                    )
                    .frame(minHeight: 230)
                } else {
                    if !albums.isEmpty {
                        albumsSection
                    }
                    if !songs.isEmpty {
                        songsSection
                    }
                }
                MiniPlayerBottomSpacer()
            }
            .padding(.bottom, 34)
        }
        .background(AppBackground())
        .navigationTitle(artist.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                SettingsToolbarLink()
            }
        }
        .task { await reload() }
    }

    private var hero: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Theme.accent.opacity(0.36), Theme.accent.opacity(0.08), .clear],
                            center: .center,
                            startRadius: 10,
                            endRadius: 130
                        )
                    )
                    .frame(width: 276, height: 276)

                ArtworkView(
                    url: client.imageURL(itemID: artist.id, maxHeight: 480),
                    size: 144,
                    cornerRadius: 72,
                    symbol: "music.mic"
                )
                .shadow(color: .black.opacity(0.45), radius: 22, y: 10)
                .overlay {
                    Circle().strokeBorder(.white.opacity(0.14), lineWidth: 1)
                }
            }
            .frame(height: 184)

            VStack(spacing: 4) {
                Text(artist.name)
                    .font(.system(size: 28, weight: .bold))
                    .multilineTextAlignment(.center)

                if !albums.isEmpty || !songs.isEmpty {
                    Text("\(albums.count) \(albums.count == 1 ? "album" : "albums") · \(songs.count) \(songs.count == 1 ? "song" : "songs")")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .padding(.horizontal, 24)

            if !songs.isEmpty {
                Button {
                    if player.playFromUser(songs, startingAt: 0) {
                        navigation.showNowPlaying = true
                    }
                } label: {
                    Label("Play", systemImage: "play.fill")
                        .frame(maxWidth: 176)
                }
                .buttonStyle(PrimaryPillButtonStyle())
                .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 2)
    }

    private var albumsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(title: "Albums", detail: "\(albums.count)")
                .padding(.horizontal, 20)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 14) {
                    ForEach(albums) { album in
                        NavigationLink {
                            AlbumDetailView(album: album)
                        } label: {
                            AlbumCard(album: album, client: client, width: 156)
                        }
                        .buttonStyle(PressableCardButtonStyle())
                        .contextMenu { QueueMenuItems(album: album) }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 4)
            }
        }
    }

    private var songsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "Songs", detail: "\(songs.count)")

            LazyVStack(spacing: 0) {
                ForEach(Array(songs.enumerated()), id: \.element.id) { index, song in
                    Button {
                        if player.playFromUser(songs, startingAt: index) {
                            navigation.showNowPlaying = true
                        }
                    } label: {
                        SongRow(
                            song: song,
                            artworkURL: client.imageURL(itemID: song.artworkItemID, maxHeight: 160),
                            isCurrent: player.currentItem?.id == song.id
                        )
                        .padding(.horizontal, 14)
                    }
                    .buttonStyle(.plain)
                    .contextMenu { QueueMenuItems(songs: [song]) }

                    if song.id != songs.last?.id {
                        Divider()
                            .overlay(Theme.hairline)
                            .padding(.leading, 72)
                    }
                }
            }
            .padding(.vertical, 4)
            .cardSurface(radius: 22)
        }
        .padding(.horizontal, 20)
    }

    private func reload() async {
        async let loadedAlbums: Void = library.loadAlbums()
        async let loadedSongs: Void = library.loadSongs()
        _ = await (loadedAlbums, loadedSongs)
    }
}
