import SwiftUI

struct SongsView: View {
    let client: JellyfinClient

    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: AudioPlayer
    @EnvironmentObject private var navigation: AppNavigation

    var body: some View {
        Group {
            if library.songs.isEmpty {
                switch library.songsState {
                case .idle, .loading:
                    LoadingStateView(title: "Loading your songs…")
                case .failed(let message):
                    StateView(
                        symbol: "wifi.exclamationmark",
                        title: "Can't Load Songs",
                        message: message,
                        actionTitle: "Try Again"
                    ) {
                        Task { await library.loadSongs(force: true) }
                    }
                case .loaded:
                    StateView(
                        symbol: "music.note",
                        title: "No songs yet",
                        message: "No tracks were found in your Jellyfin library."
                    )
                }
            } else {
                songList
            }
        }
        .background(AppBackground())
        .navigationTitle("Songs")
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    shuffleAll()
                } label: {
                    Image(systemName: "shuffle")
                        .font(.system(size: 15, weight: .semibold))
                }
                .disabled(library.songs.isEmpty)
                .accessibilityLabel("Shuffle all songs")

                SettingsToolbarLink()
            }
        }
        .task { await library.loadSongs() }
    }

    private struct IndexedSong: Identifiable {
        let index: Int
        let song: MediaItem
        var id: String { song.id }
    }

    private struct LetterSection: Identifiable {
        let letter: String
        var items: [IndexedSong]
        var id: String { letter }
    }

    private var sections: [LetterSection] {
        var buckets: [String: [IndexedSong]] = [:]
        for (index, song) in library.songs.enumerated() {
            let letter = firstLetter(of: song.name)
            buckets[letter, default: []].append(IndexedSong(index: index, song: song))
        }
        return buckets.keys
            .sorted { lhs, rhs in
                if lhs == "#" { return false }
                if rhs == "#" { return true }
                return lhs < rhs
            }
            .map { LetterSection(letter: $0, items: buckets[$0] ?? []) }
    }

    private func firstLetter(of name: String) -> String {
        guard let first = name.trimmingCharacters(in: .whitespacesAndNewlines).first else {
            return "#"
        }
        let upper = String(first).uppercased()
        return upper.range(of: "^[A-Z]$", options: .regularExpression) != nil ? upper : "#"
    }

    private var songList: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    Image(systemName: "music.note.list")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Theme.accentBright)
                    Text("\(library.songs.count) \(library.songs.count == 1 ? "song" : "songs") · sorted by title")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                }
                .padding(.horizontal, 20)
                .padding(.top, 4)
                .padding(.bottom, 2)

                ForEach(sections) { section in
                    HStack(spacing: 10) {
                        Text(section.letter)
                            .font(.system(size: 12, weight: .bold))
                            .tracking(1.2)
                            .foregroundStyle(Theme.accentBright)
                        Rectangle()
                            .fill(Theme.hairline)
                            .frame(height: 1)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 2)

                    ForEach(section.items) { item in
                        Button {
                            play(songAt: item.index)
                        } label: {
                            SongRow(
                                song: item.song,
                                artworkURL: client.imageURL(itemID: item.song.artworkItemID, maxHeight: 180),
                                isCurrent: player.currentItem?.id == item.song.id
                            )
                            .padding(.horizontal, 20)
                        }
                        .buttonStyle(.plain)
                        .contextMenu { QueueMenuItems(songs: [item.song]) }

                        if item.id != section.items.last?.id {
                            Divider()
                                .overlay(Theme.hairline)
                                .padding(.leading, 80)
                                .padding(.trailing, 20)
                        }
                    }
                }
                MiniPlayerBottomSpacer()
            }
            .padding(.bottom, 26)
        }
        .refreshable { await library.loadSongs(force: true) }
    }

    private func play(songAt index: Int) {
        guard library.songs.indices.contains(index) else { return }
        if player.playFromUser(library.songs, startingAt: index) {
            navigation.showNowPlaying = true
        }
    }

    private func shuffleAll() {
        let shuffled = library.songs.shuffled()
        guard !shuffled.isEmpty else { return }
        if player.playFromUser(shuffled, startingAt: 0) {
            navigation.showNowPlaying = true
        }
    }
}

struct SongRow: View {
    let song: MediaItem
    let artworkURL: URL?
    let isCurrent: Bool

    var body: some View {
        HStack(spacing: 12) {
            ArtworkView(url: artworkURL, size: 48, cornerRadius: 10)
                .shadow(color: .black.opacity(isCurrent ? 0.35 : 0.18), radius: 6, y: 3)

            VStack(alignment: .leading, spacing: 2) {
                Text(song.name)
                    .font(.system(size: 15, weight: isCurrent ? .semibold : .medium))
                    .foregroundStyle(isCurrent ? Theme.accentBright : Theme.textPrimary)
                    .lineLimit(1)
                Text(song.artistAlbumLine ?? song.subtitle ?? "Unknown artist")
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            if isCurrent {
                Image(systemName: "waveform")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.accentBright)
            }

            Text(Fmt.time(song.duration))
                .font(.system(size: 12, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(Theme.textTertiary)
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
    }
}
