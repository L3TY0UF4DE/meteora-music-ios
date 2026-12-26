import SwiftUI

struct HomeView: View {
    let client: JellyfinClient

    @EnvironmentObject private var sessionStore: SessionStore
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var navigation: AppNavigation
    @EnvironmentObject private var snow: SnowState
    @EnvironmentObject private var player: AudioPlayer

    @State private var showSantaGame = false
    @State private var lastSnowLongPressAt = Date.distantPast
    @State private var resumeSnapshot: PlaybackResumeSnapshot?

    private var serverName: String {
        sessionStore.session?.displayServerName ?? "your server"
    }

    private var userName: String {
        let name = sessionStore.session?.userName ?? ""
        return name.isEmpty ? "listener" : name
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<12: return "Good morning"
        case 12..<17: return "Good afternoon"
        default: return "Good evening"
        }
    }

    var body: some View {
        Group {
            if library.recentAlbums.isEmpty {
                switch library.recentAlbumsState {
                case .idle, .loading:
                    LoadingStateView(title: "Loading your music…")
                case .failed(let message):
                    StateView(
                        symbol: "wifi.exclamationmark",
                        title: "Can't Load Home",
                        message: message,
                        actionTitle: "Try Again"
                    ) {
                        Task { await library.loadRecentAlbums(force: true) }
                    }
                case .loaded:
                    StateView(
                        symbol: "music.note.list",
                        title: "Your library is empty",
                        message: "This Jellyfin server doesn't have any music yet.",
                        actionTitle: "Refresh"
                    ) {
                        Task { await library.refreshHome() }
                    }
                }
            } else {
                homeContent
            }
        }
        .background(AppBackground())
        .navigationTitle("Home")
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                libraryMenu
                NavigationLink {
                    SettingsView()
                } label: {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 15, weight: .semibold))
                }
                .accessibilityLabel("Settings")

                Button {
                    guard Date().timeIntervalSince(lastSnowLongPressAt) > 0.4 else { return }
                    withAnimation(.easeInOut(duration: 0.35)) {
                        snow.toggle()
                    }
                } label: {
                    Image(systemName: "snowflake")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(snow.isEnabled ? Theme.accentBright : Color.primary)
                }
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
            }
        }
        .task { await library.loadRecentAlbums() }
        .onAppear { resumeSnapshot = PlaybackResumeStore.load() }
        .fullScreenCover(isPresented: $showSantaGame) {
            SantaGameView()
        }
    }

    /// Sits immediately to the left of Settings in the Home toolbar. Each
    /// entry is one of the server's music libraries; the current one is ticked.
    private var libraryMenu: some View {
        Menu {
            Section("Switch Library") {
                if library.libraries.isEmpty {
                    switch library.librariesState {
                    case .failed(let message):
                        Text(message)
                        Button {
                            Task { await library.loadLibraries() }
                        } label: {
                            Label("Try Again", systemImage: "arrow.clockwise")
                        }
                    default:
                        Text("No music libraries found")
                    }
                } else {
                    ForEach(library.libraries) { item in
                        Button {
                            library.selectLibrary(item.id)
                        } label: {
                            Label(
                                item.name,
                                systemImage: item.id == library.selectedLibraryID
                                    ? "checkmark.circle.fill"
                                    : "circle"
                            )
                        }
                    }
                }
            }
        } label: {
            Image(systemName: "square.stack.3d.up.fill")
                .font(.system(size: 15, weight: .semibold))
        }
        .accessibilityLabel("Switch Library")
    }

    private var homeContent: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 26) {
                heroCard

                if let resume = resumeSnapshot, player.currentItem == nil {
                    restoreQueueCard(resume)
                }

                if let error = library.refreshError {
                    refreshBanner(error)
                }

                VStack(alignment: .leading, spacing: 14) {
                    SectionTitle(
                        title: "Recently Added",
                        detail: "\(library.recentAlbums.count) \(library.recentAlbums.count == 1 ? "album" : "albums")"
                    )

                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(alignment: .top, spacing: 14) {
                            ForEach(library.recentAlbums) { album in
                                NavigationLink {
                                    AlbumDetailView(album: album)
                                } label: {
                                    AlbumCard(album: album, client: client, width: 154)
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

                browseSection
                MiniPlayerBottomSpacer()
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .refreshable { await library.refreshHome() }
    }

    private func restoreQueueCard(_ snapshot: PlaybackResumeSnapshot) -> some View {
        Button {
            player.restoreResume(snapshot)
            resumeSnapshot = nil
            navigation.showNowPlaying = true
        } label: {
            HStack(spacing: 13) {
                ZStack {
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(Theme.accentGradient)
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .frame(width: 46, height: 46)

                VStack(alignment: .leading, spacing: 2) {
                    Text("RESTORE QUEUE")
                        .font(.system(size: 10.5, weight: .semibold))
                        .tracking(1.3)
                        .foregroundStyle(Theme.accentBright)
                    Text(snapshot.currentItem?.name ?? "Previous queue")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text("Resume at \(Fmt.time(snapshot.position)) · \(snapshot.upcomingCount) \(snapshot.upcomingCount == 1 ? "track" : "tracks")")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                }

                Spacer(minLength: 8)

                Image(systemName: "play.fill")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(Theme.accent.opacity(0.25), in: Circle())
            }
            .padding(14)
            .cardSurface(radius: 20)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Restore queue, \(snapshot.currentItem?.name ?? "previous track"), at \(Fmt.time(snapshot.position))")
    }

    private var heroCard: some View {
        ZStack(alignment: .leading) {
            LinearGradient(
                colors: [
                    Color(red: 0.36, green: 0.22, blue: 0.68),
                    Color(red: 0.22, green: 0.14, blue: 0.43),
                    Color(red: 0.11, green: 0.08, blue: 0.20)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color.white.opacity(0.24), .clear],
                        center: .center,
                        startRadius: 0,
                        endRadius: 100
                    )
                )
                .frame(width: 200, height: 200)
                .offset(x: 128, y: -40)

            Image(systemName: "waveform")
                .font(.system(size: 124, weight: .bold))
                .foregroundStyle(.white.opacity(0.085))
                .rotationEffect(.degrees(-12))
                .offset(x: 108, y: 10)

            VStack(alignment: .leading, spacing: 5) {
                Text("\(greeting), \(userName)")
                    .font(.system(size: 23, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)

                Text(library.selectedLibrary.map { "Here's what's new in \($0.name)." }
                    ?? "Here's what's new in your library.")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.white.opacity(0.68))

                HStack(spacing: 6) {
                    Image(systemName: "server.rack")
                        .font(.system(size: 10, weight: .semibold))
                    Text(serverName)
                        .font(.system(size: 11.5, weight: .semibold))
                        .lineLimit(1)
                }
                .foregroundStyle(.white.opacity(0.86))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(.white.opacity(0.13), in: Capsule())
                .overlay {
                    Capsule().strokeBorder(.white.opacity(0.12), lineWidth: 0.6)
                }
                .padding(.top, 8)
            }
            .padding(20)
        }
        .frame(height: 152)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [.white.opacity(0.26), .white.opacity(0.05)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.9
                )
        }
        .shadow(color: .black.opacity(0.35), radius: 18, y: 8)
    }

    private var browseSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(title: "Browse Your Library")

            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 12),
                    GridItem(.flexible(), spacing: 12)
                ],
                spacing: 12
            ) {
                HomeShortcutTile(
                    title: "Albums",
                    subtitle: "Full collection",
                    icon: "square.stack.fill",
                    colors: [
                        Color(red: 0.52, green: 0.32, blue: 0.96),
                        Color(red: 0.34, green: 0.20, blue: 0.74)
                    ]
                ) {
                    navigation.selectedTab = .albums
                }

                HomeShortcutTile(
                    title: "Artists",
                    subtitle: "Every artist",
                    icon: "music.mic",
                    colors: [
                        Color(red: 0.88, green: 0.35, blue: 0.68),
                        Color(red: 0.48, green: 0.18, blue: 0.50)
                    ]
                ) {
                    navigation.selectedTab = .artists
                }

                HomeShortcutTile(
                    title: "Songs",
                    subtitle: "All tracks",
                    icon: "music.note.list",
                    colors: [
                        Color(red: 0.22, green: 0.58, blue: 0.90),
                        Color(red: 0.12, green: 0.30, blue: 0.60)
                    ]
                ) {
                    navigation.selectedTab = .songs
                }

                HomeShortcutTile(
                    title: "Search",
                    subtitle: "Find anything",
                    icon: "magnifyingglass",
                    colors: [
                        Color(red: 0.92, green: 0.54, blue: 0.24),
                        Color(red: 0.54, green: 0.26, blue: 0.18)
                    ]
                ) {
                    navigation.selectedTab = .search
                }
            }
        }
    }

    private func refreshBanner(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.orange)
                .padding(.top, 1)
            Text("Couldn't refresh: \(message)")
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.86))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Button("Dismiss") { library.refreshError = nil }
                .font(.system(size: 12.5, weight: .semibold))
                .buttonStyle(.plain)
                .foregroundStyle(Theme.accentBright)
        }
        .padding(12)
        .background(Theme.surface.opacity(0.9), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.orange.opacity(0.25), lineWidth: 0.8)
        }
    }
}

private struct HomeShortcutTile: View {
    let title: String
    let subtitle: String
    let icon: String
    let colors: [Color]
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 11) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: colors,
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(.white.opacity(0.18), lineWidth: 0.7)
                    Image(systemName: icon)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                }
                .frame(width: 38, height: 38)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                    Text(subtitle)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardSurface(radius: 18)
        }
        .buttonStyle(PressableCardButtonStyle())
    }
}
