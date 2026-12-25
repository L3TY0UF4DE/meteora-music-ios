import SwiftUI

enum AppTab: Hashable {
    case home, albums, search, artists, songs
}

/// Signed-in shell: five tabs, each with its own navigation stack and a shared
/// mini player that always sits above the tab bar. Now Playing is a dedicated
/// full-screen page rather than a sheet over the library.
struct MainTabView: View {
    let session: JellyfinSession
    let client: JellyfinClient

    @EnvironmentObject private var navigation: AppNavigation
    @StateObject private var library: LibraryStore

    init(session: JellyfinSession, client: JellyfinClient) {
        self.session = session
        self.client = client
        _library = StateObject(wrappedValue: LibraryStore(client: client, userID: session.userID))
    }

    private var isLoadingLibraries: Bool {
        switch library.librariesState {
        case .idle: return true
        case .loading: return library.libraries.isEmpty
        default: return false
        }
    }

    var body: some View {
        Group {
            if isLoadingLibraries {
                ZStack {
                    AppBackground()
                    LoadingStateView(title: "Finding your libraries…")
                }
            } else {
                TabView(selection: $navigation.selectedTab) {
                    TabScaffold(client: client, showNowPlaying: $navigation.showNowPlaying) {
                        HomeView(client: client)
                    }
                    .tabItem { Label("Home", systemImage: "house.fill") }
                    .tag(AppTab.home)

                    TabScaffold(client: client, showNowPlaying: $navigation.showNowPlaying) {
                        AlbumsView(client: client)
                    }
                    .tabItem { Label("Albums", systemImage: "square.stack.fill") }
                    .tag(AppTab.albums)

                    TabScaffold(client: client, showNowPlaying: $navigation.showNowPlaying) {
                        SearchView(client: client)
                    }
                    .tabItem { Label("Search", systemImage: "magnifyingglass") }
                    .tag(AppTab.search)

                    TabScaffold(client: client, showNowPlaying: $navigation.showNowPlaying) {
                        ArtistsView(client: client)
                    }
                    .tabItem { Label("Artists", systemImage: "music.mic") }
                    .tag(AppTab.artists)

                    TabScaffold(client: client, showNowPlaying: $navigation.showNowPlaying) {
                        SongsView(client: client)
                    }
                    .tabItem { Label("Songs", systemImage: "music.note.list") }
                    .tag(AppTab.songs)
                }
                // Recreate the tabs (and their `.task` loaders) after switching
                // libraries so stale navigation stacks and data don't carry over.
                .id(library.selectedLibraryID ?? "all-libraries")
                .environmentObject(library)
                .tint(Theme.accentBright)
                .fullScreenCover(isPresented: $navigation.showNowPlaying) {
                    NowPlayingView()
                }
            }
        }
        .task { await library.loadLibraries() }
    }
}

struct TabScaffold<Content: View>: View {
    let client: JellyfinClient
    @Binding var showNowPlaying: Bool
    @ViewBuilder let content: () -> Content
    @EnvironmentObject private var player: AudioPlayer

    var body: some View {
        NavigationStack {
            content()
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if player.currentItem != nil {
                VStack(spacing: 7) {
                    if let error = player.errorMessage {
                        PlaybackErrorBanner(
                            message: error,
                            onRetry: { player.retryCurrentTrack() },
                            onDismiss: { player.errorMessage = nil }
                        )
                    }
                    MiniPlayer(client: client, onTap: { showNowPlaying = true })
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 6)
            }
        }
    }
}

/// The same Settings button that Home has always had, reused by the other
/// library tabs and their detail pages.
struct SettingsToolbarLink: View {
    var body: some View {
        NavigationLink {
            SettingsView()
        } label: {
            Image(systemName: "gearshape.fill")
                .font(.system(size: 15, weight: .semibold))
        }
        .accessibilityLabel("Settings")
    }
}
