import SwiftUI

struct AlbumDetailView: View {
    let album: MediaItem

    @EnvironmentObject private var sessionStore: SessionStore
    @EnvironmentObject private var player: AudioPlayer
    @EnvironmentObject private var navigation: AppNavigation

    @State private var tracks: [MediaItem] = []
    @State private var isLoading = true
    @State private var errorMessage: String?

    private var client: JellyfinClient? { sessionStore.client() }

    private var albumSummary: String? {
        guard let first = tracks.first else { return nil }
        let summary = first.stats.summary
        return summary.isEmpty ? nil : summary
    }

    private var metaLine: String {
        var parts: [String] = []
        if let year = album.productionYear { parts.append(String(year)) }
        if !tracks.isEmpty {
            parts.append("\(tracks.count) \(tracks.count == 1 ? "track" : "tracks")")
            let total = tracks.reduce(0) { $0 + $1.duration }
            if total > 0 { parts.append(Fmt.time(total)) }
        }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                hero

                if !tracks.isEmpty {
                    actionButtons
                }

                trackSection
                MiniPlayerBottomSpacer()
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 34)
        }
        .background(AppBackground())
        .navigationTitle(album.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    QueueMenuItems(album: album)
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: 15, weight: .semibold))
                }
                .accessibilityLabel("Album options")
            }
            ToolbarItem(placement: .topBarTrailing) {
                SettingsToolbarLink()
            }
        }
        .task { await load() }
    }

    // MARK: - Hero

    private var hero: some View {
        VStack(spacing: 15) {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Theme.accent.opacity(0.32), Theme.accent.opacity(0.06), .clear],
                            center: .center,
                            startRadius: 20,
                            endRadius: 170
                        )
                    )
                    .frame(width: 320, height: 320)

                ArtworkView(
                    url: client?.imageURL(itemID: album.id, maxHeight: 900),
                    size: 244,
                    cornerRadius: 22
                )
                .shadow(color: .black.opacity(0.5), radius: 26, y: 14)
                .overlay {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(.white.opacity(0.14), lineWidth: 0.9)
                }
            }
            .frame(height: 268)

            VStack(spacing: 5) {
                Text(album.name)
                    .font(.system(size: 26, weight: .bold))
                    .multilineTextAlignment(.center)
                    .lineLimit(3)

                if let artist = album.artistLine {
                    Text(artist)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.accentBright)
                        .lineLimit(1)
                }

                if !metaLine.isEmpty {
                    Text(metaLine)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .padding(.horizontal, 12)

            if let albumSummary {
                HStack(spacing: 7) {
                    Image(systemName: "waveform")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Theme.accentBright)
                    Text(albumSummary)
                        .font(.system(size: 11.5, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(.white.opacity(0.78))
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                }
                .padding(.horizontal, 13)
                .padding(.vertical, 7)
                .background(.white.opacity(0.065), in: Capsule())
                .overlay {
                    Capsule().strokeBorder(.white.opacity(0.09), lineWidth: 0.8)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 2)
    }

    private var actionButtons: some View {
        HStack(spacing: 12) {
            Button {
                playCollection(tracks, shuffled: false)
            } label: {
                Label("Play", systemImage: "play.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(PrimaryPillButtonStyle())

            Button {
                playCollection(tracks, shuffled: true)
            } label: {
                Label("Shuffle", systemImage: "shuffle")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(GlassPillButtonStyle())
        }
        .padding(.top, 2)
    }

    // MARK: - Tracks

    private var trackSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !tracks.isEmpty {
                SectionTitle(title: "Tracks", detail: "\(tracks.count)")
            }

            if isLoading {
                loadingTracks
            } else if let errorMessage {
                errorCard(errorMessage)
            } else if tracks.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "music.note")
                        .font(.system(size: 26, weight: .semibold))
                        .foregroundStyle(Theme.accentBright)
                    Text("No tracks on this album")
                        .font(.system(size: 16, weight: .semibold))
                    Text("Jellyfin didn't return any audio tracks for this release.")
                        .font(.system(size: 13.5))
                        .foregroundStyle(Theme.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 30)
                .padding(.horizontal, 20)
                .cardSurface(radius: 22)
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(Array(tracks.enumerated()), id: \.element.id) { index, track in
                        TrackRow(
                            track: track,
                            number: index + 1,
                            isCurrent: player.currentItem?.id == track.id && player.currentItem != nil
                        ) {
                            play(trackAt: index)
                        }
                        .padding(.horizontal, 6)
                        .contextMenu { QueueMenuItems(songs: [track]) }

                        if track.id != tracks.last?.id {
                            Divider()
                                .overlay(Theme.hairline)
                                .padding(.leading, 66)
                                .padding(.trailing, 16)
                        }
                    }
                }
                .padding(.vertical, 5)
                .cardSurface(radius: 22)
            }
        }
    }

    private var loadingTracks: some View {
        VStack(spacing: 0) {
            ForEach(0..<6, id: \.self) { _ in
                HStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(.white.opacity(0.07))
                        .frame(width: 18, height: 11)
                    VStack(alignment: .leading, spacing: 6) {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(.white.opacity(0.08))
                            .frame(height: 11)
                        RoundedRectangle(cornerRadius: 4)
                            .fill(.white.opacity(0.05))
                            .frame(width: 110, height: 8)
                    }
                    Spacer()
                    RoundedRectangle(cornerRadius: 4)
                        .fill(.white.opacity(0.05))
                        .frame(width: 28, height: 8)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 13)
            }
        }
        .padding(.vertical, 5)
        .cardSurface(radius: 22)
    }

    private func errorCard(_ message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 25, weight: .semibold))
                .foregroundStyle(Theme.accentBright)
            Text(message)
                .font(.system(size: 14))
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button("Try Again") {
                Task { await load() }
            }
            .buttonStyle(GlassPillButtonStyle())
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 26)
        .padding(.horizontal, 20)
        .cardSurface(radius: 22)
    }

    // MARK: - Actions

    private func play(trackAt index: Int) {
        guard tracks.indices.contains(index) else { return }
        if player.playFromUser(tracks, startingAt: index) {
            navigation.showNowPlaying = true
        }
    }

    private func playCollection(_ items: [MediaItem], shuffled: Bool) {
        guard !items.isEmpty else { return }
        let queue = shuffled ? items.shuffled() : items
        player.playFromUser(queue, startingAt: 0)
        if SettingsKeys.shouldAutoOpenNowPlaying {
            navigation.showNowPlaying = true
        }
    }

    private func load() async {
        guard let client, let session = sessionStore.session else { return }
        isLoading = tracks.isEmpty
        defer { isLoading = false }

        do {
            tracks = try await client.tracks(inAlbum: album.id, userID: session.userID)
            errorMessage = nil
        } catch {
            if tracks.isEmpty {
                errorMessage = error.localizedDescription
            }
        }
    }
}

// MARK: - Track row

struct TrackRow: View {
    let track: MediaItem
    let number: Int
    let isCurrent: Bool
    let onPlay: () -> Void
    @AppStorage(SettingsKeys.showAudioDetails) private var showAudioDetails = true

    var body: some View {
        Button(action: onPlay) {
            HStack(spacing: 12) {
                Group {
                    if isCurrent {
                        Image(systemName: "waveform")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.accentBright)
                    } else {
                        Text("\(track.indexNumber ?? number)")
                            .font(.system(size: 13, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(Theme.textTertiary)
                    }
                }
                .frame(width: 24, alignment: .trailing)

                VStack(alignment: .leading, spacing: 3) {
                    Text(track.name)
                        .font(.system(size: 15, weight: isCurrent ? .semibold : .medium))
                        .foregroundStyle(isCurrent ? Theme.accentBright : Theme.textPrimary)
                        .lineLimit(1)
                    if showAudioDetails {
                        StatsBadge(stats: track.stats)
                    }
                }

                Spacer(minLength: 8)

                Text(Fmt.time(track.duration))
                    .font(.system(size: 12, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(Theme.textTertiary)
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 8)
            .background(
                isCurrent ? Theme.accent.opacity(0.11) : Color.clear,
                in: RoundedRectangle(cornerRadius: 13, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
