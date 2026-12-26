import SwiftUI
import UIKit

private enum LyricsViewState: Equatable {
    case idle
    case loading
    case loaded(LyricsDocument)
    case notFound
    case failed
}

struct NowPlayingView: View {
    @EnvironmentObject private var player: AudioPlayer
    @EnvironmentObject private var sessionStore: SessionStore
    @EnvironmentObject private var snow: SnowState
    @Environment(\.dismiss) private var dismiss
    @AppStorage(SettingsKeys.circlePlayButton) private var circlePlayButton = false

    @State private var showLyrics = false
    @State private var showQueue = false
    @State private var lyricsState: LyricsViewState = .idle
    @State private var lyricsTrackID: String?
    @State private var showSantaGame = false
    @State private var lastSnowLongPressAt = Date.distantPast

    private var track: MediaItem? { player.currentItem }
    private var stats: AudioStats { track?.stats ?? AudioStats() }

    private var lyricsTaskKey: String {
        "\(track?.id ?? "none")|\(showLyrics)"
    }

    private var lyricsSubtitle: String {
        switch lyricsState {
        case .loaded(let document):
            return document.isSynced ? "Live synced lyrics" : "Plain text"
        case .loading, .idle, .notFound, .failed:
            return "Jellyfin lyrics"
        }
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                ambientBackground

                if let track {
                    VStack(spacing: 0) {
                        topBar
                        if showLyrics {
                            lyricsLayout(for: track)
                        } else {
                            playerLayout(for: track, artSize: artworkSize(for: proxy.size))
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.bottom, 10)
                } else {
                    StateView(
                        symbol: "music.note",
                        title: "Nothing Playing",
                        message: "Pick a track from your library to start listening."
                    )
                }

                if snow.isEnabled {
                    SnowfallView()
                        .ignoresSafeArea()
                        .transition(.opacity)
                        .zIndex(3)
                }
            }
        }
        .task(id: lyricsTaskKey) {
            guard showLyrics, let track else { return }
            if lyricsTrackID == track.id, case .loaded = lyricsState { return }
            await loadLyrics(for: track)
        }
        .sheet(isPresented: $showQueue) {
            QueueSheetView()
        }
        .fullScreenCover(isPresented: $showSantaGame) {
            SantaGameView()
        }
    }

    private func artworkSize(for size: CGSize) -> CGFloat {
        let widthLimit = size.width - 44
        let heightLimit = max(220, size.height - 330)
        return min(max(min(widthLimit, heightLimit), 220), 396)
    }

    // MARK: - Layouts

    @ViewBuilder
    private func playerLayout(for track: MediaItem, artSize: CGFloat) -> some View {
        VStack(spacing: 0) {
            Spacer(minLength: 8)

            ArtworkView(
                url: artworkURL(for: track),
                size: artSize,
                cornerRadius: max(20, artSize * 0.065)
            )
            .shadow(color: .black.opacity(0.55), radius: 30, y: 16)
            .overlay {
                RoundedRectangle(cornerRadius: max(20, artSize * 0.065), style: .continuous)
                    .strokeBorder(.white.opacity(0.14), lineWidth: 0.9)
            }

            Spacer(minLength: 18)
            progressBlock(for: track)

            if player.errorMessage != nil {
                Spacer(minLength: 14)
                errorPanel
                Spacer(minLength: 8)
            } else {
                Spacer(minLength: 14)
                AudioQualityCard(stats: stats)
                Spacer(minLength: 12)
                transport
                Spacer(minLength: 4)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private func lyricsLayout(for track: MediaItem) -> some View {
        VStack(spacing: 0) {
            titles(for: track)
                .padding(.top, 8)

            lyricsContent(for: track)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            if player.errorMessage != nil {
                errorPanel
                    .padding(.top, 8)
            } else {
                NowPlayingScrubber()
                transport
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Background and chrome

    @ViewBuilder
    private var ambientBackground: some View {
        ZStack {
            Color.black
            if let track, let url = artworkURL(for: track) {
                AmbientArtworkView(url: url)
            }
            LinearGradient(
                stops: [
                    .init(color: .black.opacity(0.0), location: 0.0),
                    .init(color: .black.opacity(0.16), location: 0.42),
                    .init(color: .black.opacity(0.42), location: 0.78),
                    .init(color: .black.opacity(0.60), location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            RadialGradient(
                colors: [Theme.accent.opacity(0.18), .clear],
                center: .top,
                startRadius: 0,
                endRadius: 340
            )
        }
        .ignoresSafeArea()
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white.opacity(0.92))
                    .frame(width: 40, height: 40)
                    .background(.white.opacity(0.11), in: Circle())
                    .overlay {
                        Circle().strokeBorder(.white.opacity(0.12), lineWidth: 0.8)
                    }
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Back")

            Spacer(minLength: 8)

            VStack(spacing: 2) {
                Text(showLyrics ? "LYRICS" : "NOW PLAYING")
                    .font(.system(size: 10.5, weight: .semibold))
                    .tracking(1.5)
                    .foregroundStyle(.white.opacity(0.62))
                if showLyrics {
                    Text(lyricsSubtitle)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.42))
                }
            }
            .frame(height: 40)

            Spacer(minLength: 8)

            Button {
                showQueue = true
            } label: {
                Image(systemName: "list.bullet")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white.opacity(0.92))
                    .frame(width: 40, height: 40)
                    .background(.white.opacity(0.11), in: Circle())
                    .overlay {
                        Circle().strokeBorder(.white.opacity(0.12), lineWidth: 0.8)
                    }
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("View queue")
        }
        .padding(.top, 4)
    }

    private func titles(for track: MediaItem) -> some View {
        VStack(spacing: 4) {
            Text(track.name)
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .lineLimit(2)

            Text(track.artistAlbumLine ?? "Unknown artist")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.white.opacity(0.58))
                .multilineTextAlignment(.center)
                .lineLimit(1)
        }
        .padding(.horizontal, 8)
    }

    private func metadataLine(for track: MediaItem) -> String {
        let parts = [track.artistLine, track.album].compactMap { value -> String? in
            guard let value, !value.isEmpty else { return nil }
            return value
        }
        return parts.isEmpty ? "Unknown artist" : parts.joined(separator: " • ")
    }

    /// Song, artist and album live with the scrubber so the artwork gets the
    /// full width of the page.
    private func progressBlock(for track: MediaItem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                Text(track.name)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
                Text(metadataLine(for: track))
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.white.opacity(0.62))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            NowPlayingScrubber()
        }
    }

    private var transport: some View {
        VStack(spacing: 10) {
            HStack(spacing: 16) {
            Button {
                guard Date().timeIntervalSince(lastSnowLongPressAt) > 0.4 else { return }
                withAnimation(.easeInOut(duration: 0.35)) {
                    snow.toggle()
                }
            } label: {
                Image(systemName: "snowflake")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(snow.isEnabled ? Color.white : Color.white.opacity(0.82))
                    .frame(width: 44, height: 44)
                    .background(
                        snow.isEnabled
                            ? AnyShapeStyle(Theme.accentGradient)
                            : AnyShapeStyle(Color.white.opacity(0.095)),
                        in: Circle()
                    )
                    .overlay {
                        Circle().strokeBorder(
                            .white.opacity(snow.isEnabled ? 0.24 : 0.10),
                            lineWidth: 0.8
                        )
                    }
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(snow.isEnabled ? "Turn off snow" : "Let it snow")
            .accessibilityValue(snow.isEnabled ? "On" : "Off")
            .accessibilityHint("Hold for a Christmas surprise")
            .simultaneousGesture(
                LongPressGesture(minimumDuration: 0.55)
                    .onEnded { _ in
                        lastSnowLongPressAt = Date()
                        showSantaGame = true
                    }
            )

            Button {
                player.previous()
            } label: {
                Image(systemName: "backward.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!player.hasPrevious)
            .opacity(player.hasPrevious ? 1 : 0.28)
            .accessibilityLabel("Previous track")

            Button {
                player.togglePlayPause()
            } label: {
                ZStack {
                    RoundedRectangle(cornerRadius: player.isPlaying || circlePlayButton ? 36 : 16, style: .continuous)
                        .fill(.white)
                        .frame(width: 72, height: 72)
                        .shadow(color: .black.opacity(0.36), radius: 16, y: 8)
                        .animation(.spring(response: 0.38, dampingFraction: 0.78), value: player.isPlaying)
                    if player.isBuffering {
                        ProgressView()
                            .tint(.black)
                    } else {
                        Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 26, weight: .bold))
                            .foregroundStyle(.black)
                            .offset(x: player.isPlaying ? 0 : 2)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(player.isPlaying ? "Pause" : "Play")

            Button {
                player.next()
            } label: {
                Image(systemName: "forward.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!player.hasNext)
            .opacity(player.hasNext ? 1 : 0.28)
            .accessibilityLabel("Next track")

            Button {
                showLyrics.toggle()
            } label: {
                Image(systemName: showLyrics ? "quote.bubble.fill" : "quote.bubble")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(showLyrics ? Color.white : Color.white.opacity(0.82))
                    .frame(width: 44, height: 44)
                    .background(
                        showLyrics
                            ? AnyShapeStyle(Theme.accentGradient)
                            : AnyShapeStyle(Color.white.opacity(0.095)),
                        in: Circle()
                    )
                    .overlay {
                        Circle().strokeBorder(
                            .white.opacity(showLyrics ? 0.24 : 0.10),
                            lineWidth: 0.8
                        )
                    }
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(showLyrics ? "Hide lyrics" : "Show lyrics")
            }
            .foregroundStyle(.white)
            .padding(.top, 2)

            volumeControl
        }
    }

    private var volumeControl: some View {
        HStack(spacing: 8) {
            Image(systemName: "speaker.fill")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white.opacity(0.42))
            Slider(value: $player.volume, in: 0...1)
                .tint(Theme.accentBright)
                .accessibilityLabel("Volume")
            Image(systemName: "speaker.wave.3.fill")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white.opacity(0.58))
            AudioRoutePickerButton()
                .frame(width: 34, height: 40)
        }
        .padding(.horizontal, 12)
        .frame(height: 44)
        .background(.white.opacity(0.065), in: Capsule())
    }

    private var errorPanel: some View {
        VStack(spacing: 11) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(.orange)

            Text("Couldn't Play This Track")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.white)

            Text(player.errorMessage ?? "")
                .font(.system(size: 13))
                .foregroundStyle(.white.opacity(0.58))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                player.retryCurrentTrack()
            } label: {
                Label("Try Again", systemImage: "arrow.clockwise")
            }
            .buttonStyle(PrimaryPillButtonStyle())

            Button("Dismiss") {
                player.errorMessage = nil
            }
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(.white.opacity(0.56))
            .buttonStyle(.plain)
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(.white.opacity(0.10), lineWidth: 0.8)
        }
    }

    // MARK: - Lyrics

    @ViewBuilder
    private func lyricsContent(for track: MediaItem) -> some View {
        switch lyricsState {
        case .idle, .loading:
            VStack(spacing: 14) {
                Spacer()
                ProgressView()
                    .controlSize(.large)
                    .tint(.white.opacity(0.85))
                Text("Loading lyrics…")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.white.opacity(0.56))
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

        case .notFound:
            VStack(spacing: 14) {
                Spacer()
                ZStack {
                    Circle()
                        .fill(.white.opacity(0.08))
                        .frame(width: 88, height: 88)
                    Circle()
                        .strokeBorder(.white.opacity(0.12), lineWidth: 0.8)
                        .frame(width: 88, height: 88)
                    Image(systemName: "quote.bubble")
                        .font(.system(size: 30, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.80))
                }
                Text("Lyrics not found")
                    .font(.system(size: 21, weight: .bold))
                    .foregroundStyle(.white)
                Text("Jellyfin doesn't have lyrics for this track.")
                    .font(.system(size: 15))
                    .foregroundStyle(.white.opacity(0.56))
                    .multilineTextAlignment(.center)
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

        case .failed:
            VStack(spacing: 14) {
                Spacer()
                ZStack {
                    Circle()
                        .fill(.white.opacity(0.08))
                        .frame(width: 88, height: 88)
                    Circle()
                        .strokeBorder(.white.opacity(0.12), lineWidth: 0.8)
                        .frame(width: 88, height: 88)
                    Image(systemName: "wifi.exclamationmark")
                        .font(.system(size: 30, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.80))
                }
                Text("Couldn't load lyrics")
                    .font(.system(size: 21, weight: .bold))
                    .foregroundStyle(.white)
                Text("Check your connection and try again.")
                    .font(.system(size: 15))
                    .foregroundStyle(.white.opacity(0.56))
                    .multilineTextAlignment(.center)
                Button("Try Again") {
                    Task { await loadLyrics(for: track) }
                }
                .buttonStyle(PrimaryPillButtonStyle())
                .padding(.top, 4)
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

        case .loaded(let document):
            if document.isSynced {
                SyncedLyricsView(document: document)
            } else {
                PlainLyricsView(document: document)
            }
        }
    }

    private func loadLyrics(for track: MediaItem) async {
        guard let client = sessionStore.client() else {
            lyricsState = .failed
            return
        }
        lyricsTrackID = track.id
        lyricsState = .loading
        let result = await LyricsService.shared.result(for: track, client: client)
        guard !Task.isCancelled, player.currentItem?.id == track.id else { return }
        switch result {
        case .found(let document):
            lyricsState = .loaded(document)
        case .notFound:
            lyricsState = .notFound
        case .failed:
            lyricsState = .failed
        }
    }

    private func artworkURL(for track: MediaItem) -> URL? {
        player.artworkURL(itemID: track.artworkItemID)
    }
}

// MARK: - Playback position

private struct NowPlayingScrubber: View {
    @EnvironmentObject private var player: AudioPlayer
    @EnvironmentObject private var clock: PlaybackClock

    @State private var scrubTime: Double = 0
    @State private var isScrubbing = false

    private var displayedTime: Double {
        isScrubbing ? scrubTime : clock.currentTime
    }

    var body: some View {
        VStack(spacing: 2) {
            Slider(
                value: Binding(
                    get: { isScrubbing ? scrubTime : clock.currentTime },
                    set: { scrubTime = $0 }
                ),
                in: 0...max(clock.duration, 1),
                onEditingChanged: { editing in
                    if editing {
                        scrubTime = clock.currentTime
                        isScrubbing = true
                    } else {
                        player.seek(to: scrubTime)
                        isScrubbing = false
                    }
                }
            )
            .tint(.white)
            .disabled(clock.duration <= 0)
            .accessibilityLabel("Playback position")

            HStack {
                Text(Fmt.time(displayedTime))
                Spacer()
                Text("-" + Fmt.time(max(clock.duration - displayedTime, 0)))
            }
            .font(.system(size: 12, weight: .medium))
            .monospacedDigit()
            .foregroundStyle(.white.opacity(0.56))
            .padding(.horizontal, 2)
        }
    }
}

// MARK: - Ambient artwork

private struct AmbientArtworkView: View {
    let url: URL

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var image: UIImage?
    @State private var driftStart = Date()

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { timeline in
            let elapsed = timeline.date.timeIntervalSince(driftStart)
            let xPhase = reduceMotion ? CGFloat.zero : CGFloat(sin(elapsed * 2 * .pi / 24))
            let yPhase = reduceMotion ? CGFloat.zero : CGFloat(sin(elapsed * 2 * .pi / 18))
            GeometryReader { proxy in
                ZStack {
                    Color(red: 0.15, green: 0.09, blue: 0.27)

                    if let image {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: proxy.size.width, height: proxy.size.height)
                            .clipped()
                            .scaleEffect(1.55)
                            .blur(radius: 34, opaque: false)
                            .opacity(0.84)
                            .offset(x: xPhase * 34, y: yPhase * 26)
                    }
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
                .clipped()
            }
        }
        .ignoresSafeArea()
        .task(id: url) {
            let pixelSize = 220
            if let cached = ArtworkLoader.shared.cachedImage(for: url, maxPixelSize: pixelSize) {
                image = cached
                return
            }
            image = await ArtworkLoader.shared.image(for: url, maxPixelSize: pixelSize)
        }
    }
}

// MARK: - Lyrics views

private struct SyncedLyricsView: View {
    let document: LyricsDocument

    @EnvironmentObject private var player: AudioPlayer
    @EnvironmentObject private var clock: PlaybackClock

    private var activeIndex: Int {
        let now = clock.currentTime + 0.12
        return document.lines.lastIndex(where: { $0.time <= now }) ?? -1
    }

    var body: some View {
        let active = activeIndex
        let activeID = document.lines.indices.contains(active)
            ? document.lines[active].id
            : -1

        ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 4) {
                    Color.clear
                        .frame(height: 110)

                    ForEach(document.lines) { line in
                        lyricButton(line, isActive: line.id == activeID)
                    }

                    Text(document.attribution)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.32))
                        .frame(maxWidth: .infinity)
                        .padding(.top, 12)

                    Color.clear
                        .frame(height: 100)
                }
                .padding(.horizontal, 2)
            }
            .mask {
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0.0),
                        .init(color: .black, location: 0.10),
                        .init(color: .black, location: 0.90),
                        .init(color: .clear, location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .onAppear {
                guard activeID >= 0 else { return }
                DispatchQueue.main.async {
                    proxy.scrollTo(activeID, anchor: .center)
                }
            }
            .onChange(of: activeIndex) { _, newIndex in
                guard document.lines.indices.contains(newIndex) else { return }
                withAnimation(.easeInOut(duration: 0.35)) {
                    proxy.scrollTo(document.lines[newIndex].id, anchor: .center)
                }
            }
        }
    }

    private func lyricButton(_ line: LyricLine, isActive: Bool) -> some View {
        Button {
            player.seek(to: line.time)
        } label: {
            Text(line.text)
                .font(.system(size: 21, weight: isActive ? .bold : .semibold))
                .foregroundStyle(isActive ? Color.white : Color.white.opacity(0.36))
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 8)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .id(line.id)
        .animation(.easeInOut(duration: 0.25), value: activeIndex)
        .accessibilityLabel(line.text)
        .accessibilityHint("Seeks to this part of the song")
    }
}

private struct PlainLyricsView: View {
    let document: LyricsDocument

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(document.lines) { line in
                    Text(line.text)
                        .font(.system(size: 19, weight: .medium))
                        .foregroundStyle(.white.opacity(0.82))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Text(document.attribution)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.white.opacity(0.32))
                    .frame(maxWidth: .infinity)
                    .padding(.top, 10)
            }
            .padding(.horizontal, 4)
            .padding(.top, 18)
            .padding(.bottom, 28)
        }
    }
}
