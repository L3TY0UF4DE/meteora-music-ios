import SwiftUI
import UIKit

@main
struct MeteoraMusicApp: App {
    @StateObject private var sessionStore = SessionStore()
    @StateObject private var player = AudioPlayer()
    @StateObject private var navigation = AppNavigation()
    @StateObject private var launchExperience = LaunchExperience()
    @StateObject private var toasts = ToastCenter()
    @StateObject private var snow = SnowState()
    @StateObject private var updater = IOSUpdateController()
    @AppStorage("hasSeenHolidayMessage2026") private var hasSeenHolidayMessage = false
    @AppStorage(SettingsKeys.skipLaunchSplash) private var skipLaunchSplash = false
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
                if launchExperience.isPresented && !skipLaunchSplash {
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
                        scheduleWhatsNewAfterLaunch()
                    }
                    .transition(.opacity)
                    .zIndex(30)
                }
                if let whatsNew = updater.whatsNew {
                    WhatsNewView(
                        info: whatsNew,
                        onDismiss: { updater.dismissWhatsNew() },
                        onDisable: { updater.disableAutomaticWhatsNew() }
                    )
                    .transition(.opacity)
                    .zIndex(35)
                }
            }
            .environmentObject(sessionStore)
            .environmentObject(player)
            .environmentObject(player.clock)
            .environmentObject(navigation)
            .environmentObject(toasts)
            .environmentObject(snow)
            .environmentObject(updater)
            .tint(Theme.accent)
            .preferredColorScheme(.dark)
            .onAppear { launchExperience.start() }
            .onChange(of: launchExperience.isPresented) { _, isPresented in
                if !isPresented {
                    presentHolidayGreetingIfNeeded()
                    updater.checkForUpdatesAutomatically()
                    scheduleWhatsNewAfterLaunch()
                }
            }
            .alert(item: $updater.alert) { prompt in
                switch prompt.kind {
                case .available(let info):
                    return Alert(
                        title: Text("Update Available"),
                        message: Text("Meteora Music \(info.version) is available — you're on \(updater.currentVersion).\n\nThis is an unsigned IPA. Open its GitHub release to download and re-sign it."),
                        primaryButton: .default(Text("View Release")) {
                            if let url = info.releaseURL {
                                UIApplication.shared.open(url)
                            }
                        },
                        secondaryButton: .cancel(Text("Later")) {
                            updater.deferUpdate(info)
                        }
                    )
                case .message(let title, let body):
                    return Alert(
                        title: Text(title),
                        message: Text(body),
                        dismissButton: .default(Text("OK")) {
                            updater.dismissAlert()
                        }
                    )
                }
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

    private func scheduleWhatsNewAfterLaunch() {
        Task { @MainActor in
            // Let the splash fade, and never stack this on top of the
            // Christmas note — its dismiss closure schedules this again.
            try? await Task.sleep(nanoseconds: 900_000_000)
            guard !showHolidayMessage else { return }
            updater.presentWhatsNewIfNeededAfterLaunch()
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
