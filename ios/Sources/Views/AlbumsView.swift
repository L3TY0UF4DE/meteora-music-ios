import SwiftUI

struct AlbumsView: View {
    let client: JellyfinClient

    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: AudioPlayer
    @EnvironmentObject private var navigation: AppNavigation
    @State private var isShuffling = false

    var body: some View {
        Group {
            if library.albums.isEmpty {
                switch library.albumsState {
                case .idle, .loading:
                    LoadingStateView(title: "Loading your album collection…")
                case .failed(let message):
                    StateView(
                        symbol: "wifi.exclamationmark",
                        title: "Can't Load Albums",
                        message: message,
                        actionTitle: "Try Again"
                    ) {
                        Task { await library.loadAlbums(force: true) }
                    }
                case .loaded:
                    StateView(
                        symbol: "square.stack",
                        title: "No albums yet",
                        message: "This Jellyfin server doesn't have any albums in its music library.",
                        actionTitle: "Refresh"
                    ) {
                        Task { await library.loadAlbums(force: true) }
                    }
                }
            } else {
                albumGrid
            }
        }
        .background(AppBackground())
        .navigationTitle("Albums")
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    shuffleAll()
                } label: {
                    if isShuffling {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: "shuffle")
                            .font(.system(size: 15, weight: .semibold))
                    }
                }
                .disabled(library.albums.isEmpty || isShuffling)
                .accessibilityLabel("Shuffle all songs")

                SettingsToolbarLink()
            }
        }
        .task { await library.loadAlbums() }
    }

    private func shuffleAll() {
        guard !isShuffling else { return }
        isShuffling = true
        Task { @MainActor in
            if library.songs.isEmpty {
                await library.loadSongs()
            }
            defer { isShuffling = false }
            let shuffled = library.songs.shuffled()
            guard !shuffled.isEmpty else { return }
            if player.playFromUser(shuffled, startingAt: 0) {
                navigation.showNowPlaying = true
            }
        }
    }

    private var albumGrid: some View {
        GeometryReader { proxy in
            let cardWidth = max(120, (proxy.size.width - 40 - 16) / 2)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 6) {
                        Image(systemName: "square.stack.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Theme.accentBright)
                        Text("\(library.albums.count) \(library.albums.count == 1 ? "album" : "albums") in your collection")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(Theme.textSecondary)
                    }

                    LazyVGrid(
                        columns: [
                            GridItem(.flexible(), spacing: 16, alignment: .top),
                            GridItem(.flexible(), spacing: 16, alignment: .top)
                        ],
                        alignment: .leading,
                        spacing: 26
                    ) {
                        ForEach(library.albums) { album in
                            NavigationLink {
                                AlbumDetailView(album: album)
                            } label: {
                                AlbumCard(album: album, client: client, width: cardWidth)
                            }
                            .buttonStyle(PressableCardButtonStyle())
                            .contextMenu { QueueMenuItems(album: album) }
                        }
                    }
                    MiniPlayerBottomSpacer()
                }
                .padding(.horizontal, 20)
                .padding(.top, 4)
                .padding(.bottom, 30)
            }
            .refreshable { await library.loadAlbums(force: true) }
        }
    }
}
