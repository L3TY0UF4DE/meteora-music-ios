import SwiftUI

struct SearchView: View {
    let client: JellyfinClient

    @EnvironmentObject private var sessionStore: SessionStore
    @EnvironmentObject private var player: AudioPlayer
    @EnvironmentObject private var navigation: AppNavigation
    @EnvironmentObject private var library: LibraryStore

    @State private var query = ""
    @State private var results = SearchResults()
    @State private var isSearching = false
    @State private var hasSearched = false
    @State private var errorMessage: String?
    @State private var retryNonce = 0

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var taskID: String {
        "\(query)|\(retryNonce)|\(library.selectedLibraryID ?? "all-libraries")"
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 28) {
                content
                MiniPlayerBottomSpacer()
            }
            .padding(.horizontal, 20)
            .padding(.top, 6)
            .padding(.bottom, 28)
        }
        .background(AppBackground())
        .navigationTitle("Search")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                SettingsToolbarLink()
            }
        }
        .searchable(
            text: $query,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: "Artists, albums, songs"
        )
        .autocorrectionDisabled()
        .textInputAutocapitalization(.never)
        .task(id: taskID) {
            await search()
        }
    }

    @ViewBuilder
    private var content: some View {
        if trimmedQuery.count < 2 {
            searchPrompt(
                trimmedQuery.isEmpty
                    ? "Find artists, albums, and songs on \(sessionStore.session?.displayServerName ?? "your server")."
                    : "Keep typing to search…"
            )
        } else if isSearching && !hasSearched {
            VStack(spacing: 14) {
                ProgressView()
                    .controlSize(.large)
                    .tint(Theme.accentBright)
                Text("Searching your library…")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 90)
        } else if let errorMessage {
            StateView(
                symbol: "wifi.exclamationmark",
                title: "Search failed",
                message: errorMessage,
                actionTitle: "Try Again"
            ) {
                retryNonce += 1
            }
            .frame(height: 360)
        } else if hasSearched && results.isEmpty {
            StateView(
                symbol: "magnifyingglass",
                title: "No results for “\(trimmedQuery)”",
                message: "Try a different spelling, or search for another artist, album, or song."
            )
            .frame(height: 340)
        } else if hasSearched {
            if !results.artists.isEmpty {
                artistResults
            }
            if !results.albums.isEmpty {
                albumResults
            }
            if !results.songs.isEmpty {
                songResults
            }
        }
    }

    private func searchPrompt(_ message: String) -> some View {
        VStack(spacing: 18) {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Theme.accent.opacity(0.36), Theme.accent.opacity(0.08)],
                            center: .center,
                            startRadius: 2,
                            endRadius: 48
                        )
                    )
                    .frame(width: 94, height: 94)
                Circle()
                    .strokeBorder(.white.opacity(0.12), lineWidth: 0.8)
                    .frame(width: 94, height: 94)
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 32, weight: .semibold))
                    .foregroundStyle(Theme.accentBright)
            }

            VStack(spacing: 7) {
                Text("Find your next favorite")
                    .font(.system(size: 23, weight: .bold))
                Text(message)
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 72)
        .padding(.horizontal, 16)
    }

    private var artistResults: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(title: "Artists", detail: "\(results.artists.count)")
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 16) {
                    ForEach(results.artists) { artist in
                        NavigationLink {
                            ArtistDetailView(artist: artist, client: client)
                        } label: {
                            ArtistCircle(artist: artist, client: client, size: 84)
                        }
                        .buttonStyle(PressableCardButtonStyle())
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 4)
            }
            .padding(.horizontal, -20)
        }
    }

    private var albumResults: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(title: "Albums", detail: "\(results.albums.count)")
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 14) {
                    ForEach(results.albums) { album in
                        NavigationLink {
                            AlbumDetailView(album: album)
                        } label: {
                            AlbumCard(album: album, client: client, width: 148)
                        }
                        .buttonStyle(PressableCardButtonStyle())
                        .contextMenu { QueueMenuItems(album: album) }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 4)
            }
            .padding(.horizontal, -20)
        }
    }

    private var songResults: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "Songs", detail: "\(results.songs.count)")

            LazyVStack(spacing: 0) {
                ForEach(Array(results.songs.enumerated()), id: \.element.id) { index, song in
                    Button {
                        if player.playFromUser(results.songs, startingAt: index) {
                            navigation.showNowPlaying = true
                        }
                    } label: {
                        SongRow(
                            song: song,
                            artworkURL: client.imageURL(itemID: song.artworkItemID, maxHeight: 180),
                            isCurrent: player.currentItem?.id == song.id
                        )
                        .padding(.horizontal, 14)
                    }
                    .buttonStyle(.plain)
                    .contextMenu { QueueMenuItems(songs: [song]) }

                    if song.id != results.songs.last?.id {
                        Divider()
                            .overlay(Theme.hairline)
                            .padding(.leading, 72)
                            .padding(.trailing, 14)
                    }
                }
            }
            .padding(.vertical, 4)
            .cardSurface(radius: 22)
        }
    }

    private func search() async {
        let term = trimmedQuery
        guard term.count >= 2, let userID = sessionStore.session?.userID else {
            results = SearchResults()
            isSearching = false
            hasSearched = false
            errorMessage = nil
            return
        }

        isSearching = true
        hasSearched = false
        errorMessage = nil
        results = SearchResults()

        do {
            try await Task.sleep(nanoseconds: 280_000_000)
            guard !Task.isCancelled else { return }
            let found = try await client.search(
                term: term,
                userID: userID,
                libraryID: library.selectedLibraryID
            )
            guard !Task.isCancelled else { return }
            results = found
            hasSearched = true
            isSearching = false
        } catch is CancellationError {
            return
        } catch let error as URLError where error.code == .cancelled {
            return
        } catch {
            guard !Task.isCancelled else { return }
            errorMessage = error.localizedDescription
            hasSearched = true
            isSearching = false
        }
    }
}
