import SwiftUI

@main
struct MeteoraMusicApp: App {
    @StateObject private var sessionStore = SessionStore()
    @StateObject private var player = AudioPlayer()
    @StateObject private var navigation = AppNavigation()
    @StateObject private var launchExperience = LaunchExperience()
    @StateObject private var toasts = ToastCenter()
    @StateObject private var snow = SnowState()
    @AppStorage("hasSeenHolidayMessage2026") private var hasSeenHolidayMessage = false
    @State private var showHolidayMessage = false

    var body: some Scene {
        WindowGroup {
            ZStack(alignment: .top) {
                RootView()
                ToastHost()
                if snow.isEnabled {
                    SnowfallView()
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                        .transition(.opacity)
                        .zIndex(15)
                }
                if launchExperience.isPresented {
                    LaunchSplashView()
                        .transition(.opacity)
                        .zIndex(20)
                }
                if showHolidayMessage {
                    HolidayGreetingView {
                        hasSeenHolidayMessage = true
                        withAnimation(.easeInOut(duration: 0.25)) {
                            showHolidayMessage = false
                        }
                    }
                    .transition(.opacity)
                    .zIndex(30)
                }
            }
            .environmentObject(sessionStore)
            .environmentObject(player)
            .environmentObject(player.clock)
            .environmentObject(navigation)
            .environmentObject(toasts)
            .environmentObject(snow)
            .tint(Theme.accent)
            .preferredColorScheme(.dark)
            .onAppear { launchExperience.start() }
            .onChange(of: launchExperience.isPresented) { _, isPresented in
                if !isPresented { presentHolidayGreetingIfNeeded() }
            }
        }
    }

    private func presentHolidayGreetingIfNeeded() {
        guard !hasSeenHolidayMessage, !showHolidayMessage else { return }
        Task { @MainActor in
            // Let the splash finish fading before the note arrives.
            try? await Task.sleep(nanoseconds: 360_000_000)
            guard !hasSeenHolidayMessage, !showHolidayMessage else { return }
            withAnimation(.easeInOut(duration: 0.35)) {
                showHolidayMessage = true
            }
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var sessionStore: SessionStore
    @EnvironmentObject private var player: AudioPlayer
    @EnvironmentObject private var navigation: AppNavigation

    var body: some View {
        Group {
            if let session = sessionStore.session, let client = sessionStore.client() {
                MainTabView(session: session, client: client)
                    .id(session.userID + session.serverURL.absoluteString)
            } else {
                LoginView()
            }
        }
        .onAppear(perform: configurePlayer)
        .onChange(of: sessionStore.session) { _, newValue in
            if newValue == nil {
                navigation.showNowPlaying = false
                player.stop()
                LyricsService.shared.clear()
            }
            configurePlayer()
        }
        .task { await autoLoginIfConfigured() }
        .task(id: sessionStore.session?.accessToken) {
            await sessionStore.refreshServerInfo()
        }
    }

    /// Debug-only hook so the simulator can be driven without typing
    /// credentials by hand. Set METEORA_SERVER / _USER / _PASS.
    private func autoLoginIfConfigured() async {
        #if DEBUG
        guard sessionStore.session == nil else { return }
        let env = ProcessInfo.processInfo.environment
        guard let server = env["METEORA_SERVER"], !server.isEmpty,
              let user = env["METEORA_USER"], !user.isEmpty,
              let pass = env["METEORA_PASS"],
              let url = URL(string: server)
        else { return }

        if let session = try? await JellyfinClient.authenticate(
            serverURL: url,
            username: user,
            password: pass,
            deviceID: sessionStore.deviceID
        ) {
            sessionStore.signIn(session)
        }
        #endif
    }

    /// Hands the player a way to turn items into stream and artwork URLs.
    private func configurePlayer() {
        guard let client = sessionStore.client() else {
            player.configureReporting(client: nil)
            return
        }
        player.configure(
            streamURL: { client.streamURL(for: $0) },
            imageURL: { client.imageURL(itemID: $0, maxHeight: $1) }
        )
        player.configureReporting(client: client)
    }
}
