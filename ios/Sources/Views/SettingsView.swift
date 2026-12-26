import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var sessionStore: SessionStore
    @EnvironmentObject private var player: AudioPlayer
    @EnvironmentObject private var navigation: AppNavigation
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var updater: IOSUpdateController

    @AppStorage(SettingsKeys.showAudioDetails) private var showAudioDetails = true
    @AppStorage(SettingsKeys.autoOpenNowPlaying) private var autoOpenNowPlaying = true
    @AppStorage(SettingsKeys.skipLaunchSplash) private var skipLaunchSplash = false
    @AppStorage(SettingsKeys.automaticWhatsNew) private var automaticWhatsNew = true
    @AppStorage(SettingsKeys.circlePlayButton) private var circlePlayButton = false

    @State private var showSignOutConfirmation = false
    @State private var isRefreshing = false
    @State private var cacheCleared = false

    private var session: JellyfinSession? { sessionStore.session }
    private var serverName: String { session?.displayServerName ?? "your server" }

    private var appVersion: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "\(short) (\(build))"
    }

    private var initials: String {
        let name = session?.userName.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let letters = name.split(separator: " ").prefix(2).compactMap { $0.first }.map(String.init).joined().uppercased()
        return letters.isEmpty ? "M" : letters
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 26) {
                profileCard

                section("Playback") {
                    Toggle(isOn: $autoOpenNowPlaying) {
                        rowLabel(
                            icon: "play.rectangle.fill",
                            title: "Open player on play",
                            subtitle: "Jump to Now Playing when a track starts",
                            tint: Theme.accentBright
                        )
                    }
                    .tint(Theme.accent)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)

                    rowDivider

                    Toggle(isOn: $skipLaunchSplash) {
                        rowLabel(
                            icon: "forward.end.fill",
                            title: "Skip splash screen",
                            subtitle: "Go straight into the app on the next launch",
                            tint: Theme.cyan
                        )
                    }
                    .tint(Theme.accent)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)

                    rowDivider

                    Toggle(isOn: $circlePlayButton) {
                        rowLabel(
                            icon: "circle.fill",
                            title: "Circle play/pause button",
                            subtitle: "Keep the button circular when paused too",
                            tint: Theme.accentBright
                        )
                    }
                    .tint(Theme.accent)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)

                    rowDivider

                    Toggle(isOn: $showAudioDetails) {
                        rowLabel(
                            icon: "waveform",
                            title: "Audio details in lists",
                            subtitle: "Bitrate and sample rate under album tracks",
                            tint: Theme.accentBright
                        )
                    }
                    .tint(Theme.accent)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)

                    rowDivider

                    HStack(spacing: 12) {
                        iconTile("music.note", tint: Theme.accentBright)
                        Text("Streaming quality")
                            .font(.system(size: 15, weight: .medium))
                        Spacer(minLength: 8)
                        Text("Original file")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(Theme.textSecondary)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 13)
                }

                section("Library", footer: libraryFooterText, footerColor: libraryFooterColor) {
                    Button {
                        Task {
                            isRefreshing = true
                            await library.refreshLoaded()
                            isRefreshing = false
                        }
                    } label: {
                        HStack(spacing: 12) {
                            iconTile("arrow.clockwise", tint: Theme.cyan)
                            rowLabel(
                                title: "Refresh Library",
                                subtitle: "Reload library data from Jellyfin"
                            )
                            Spacer(minLength: 8)
                            if isRefreshing {
                                ProgressView()
                                    .controlSize(.small)
                                    .tint(Theme.accentBright)
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(isRefreshing)

                    rowDivider

                    Button {
                        Task {
                            await ArtworkLoader.shared.clear()
                            cacheCleared = true
                        }
                    } label: {
                        HStack(spacing: 12) {
                            iconTile("photo.stack.fill", tint: Theme.pink)
                            rowLabel(
                                title: "Clear Artwork Cache",
                                subtitle: "Covers reload automatically when needed"
                            )
                            Spacer(minLength: 8)
                            if cacheCleared {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(Color.green.opacity(0.85))
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }

                section("About") {
                    valueRow(
                        icon: "link",
                        title: "Server address",
                        value: session?.serverURL.absoluteString ?? "—",
                        tint: Theme.accentBright
                    )
                    rowDivider
                    valueRow(
                        icon: "server.rack",
                        title: "Server version",
                        value: session?.serverVersion ?? "—",
                        tint: Theme.accentBright
                    )
                    rowDivider
                    valueRow(
                        icon: "info.circle.fill",
                        title: "App version",
                        value: appVersion,
                        tint: Theme.accentBright
                    )
                }

                section("Updates") {
                    Toggle(isOn: $automaticWhatsNew) {
                        rowLabel(
                            title: "Show release notes after updates",
                            subtitle: "Automatically show the release-notes card once per new version"
                        )
                    }
                    .tint(Theme.accent)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)

                    rowDivider

                    Button {
                        updater.showWhatsNew()
                    } label: {
                        HStack(spacing: 12) {
                            iconTile("sparkles", tint: Theme.accentBright)
                            rowLabel(
                                title: "What’s New",
                                subtitle: "See what changed in the latest release"
                            )
                            Spacer(minLength: 8)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(Theme.textTertiary)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    rowDivider

                    Button {
                        updater.checkForUpdates(manual: true)
                    } label: {
                        HStack(spacing: 12) {
                            iconTile("arrow.down.circle.fill", tint: Theme.cyan)
                            rowLabel(
                                title: "Check for Updates",
                                subtitle: "Current version \(appVersion)"
                            )
                            Spacer(minLength: 8)
                            if updater.isChecking {
                                ProgressView()
                                    .controlSize(.small)
                                    .tint(Theme.accentBright)
                            } else {
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(Theme.textTertiary)
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(updater.isChecking)
                }

                VStack(spacing: 16) {
                    Button {
                        showSignOutConfirmation = true
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "rectangle.portrait.and.arrow.right")
                            Text("Sign Out")
                        }
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color(red: 1.0, green: 0.50, blue: 0.58))
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(Color.red.opacity(0.12), in: Capsule())
                        .overlay {
                            Capsule().strokeBorder(Color.red.opacity(0.22), lineWidth: 0.8)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Text("Meteora Music · Made for your Jellyfin library")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.textTertiary)
                        .frame(maxWidth: .infinity)
                }
                .padding(.top, 2)
                MiniPlayerBottomSpacer()
            }
            .padding(.horizontal, 20)
            .padding(.top, 6)
            .padding(.bottom, 32)
        }
        .background(AppBackground())
        .navigationTitle("Settings")
        .confirmationDialog(
            "Sign out of \(serverName)?",
            isPresented: $showSignOutConfirmation,
            titleVisibility: .visible
        ) {
            Button("Sign Out", role: .destructive) {
                navigation.showNowPlaying = false
                player.stop()
                sessionStore.signOut()
            }
        } message: {
            Text("Your saved session will be removed from this iPhone.")
        }
    }

    // MARK: - Header

    private var profileCard: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(Theme.accentGradient)
                Circle()
                    .strokeBorder(.white.opacity(0.22), lineWidth: 1)
                Text(initials)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.white)
            }
            .frame(width: 58, height: 58)
            .shadow(color: Theme.accent.opacity(0.30), radius: 12, y: 6)

            VStack(alignment: .leading, spacing: 3) {
                Text(session?.userName ?? "Listener")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                Text(session?.displayServerName ?? "Jellyfin")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
                HStack(spacing: 5) {
                    Circle()
                        .fill(Color.green.opacity(0.9))
                        .frame(width: 6, height: 6)
                    Text("Connected")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(Theme.textSecondary)
                }
                .padding(.top, 2)
            }

            Spacer(minLength: 8)

            if let version = session?.serverVersion {
                VStack(alignment: .trailing, spacing: 2) {
                    Text("v\(version)")
                        .font(.system(size: 13, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(.white.opacity(0.82))
                    Text("Jellyfin")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Theme.textTertiary)
                }
            }
        }
        .padding(16)
        .cardSurface(radius: 24)
    }

    // MARK: - Sections and rows

    private func section<Content: View>(
        _ title: String,
        footer: String? = nil,
        footerColor: Color = Theme.textTertiary,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title.uppercased())
                .font(.system(size: 11, weight: .semibold))
                .tracking(1.2)
                .foregroundStyle(Theme.textTertiary)
                .padding(.leading, 4)

            VStack(spacing: 0) {
                content()
            }
            .cardSurface(radius: 22)

            if let footer {
                Text(footer)
                    .font(.system(size: 12.5))
                    .foregroundStyle(footerColor)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
            }
        }
    }

    private var rowDivider: some View {
        Divider()
            .overlay(Theme.hairline)
            .padding(.leading, 60)
    }

    private func iconTile(_ systemName: String, tint: Color) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(tint.opacity(0.16))
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(tint.opacity(0.18), lineWidth: 0.6)
            Image(systemName: systemName)
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(tint)
        }
        .frame(width: 32, height: 32)
    }

    private func rowLabel(
        icon: String? = nil,
        title: String,
        subtitle: String? = nil,
        tint: Color = Theme.accentBright
    ) -> some View {
        HStack(spacing: 12) {
            if let icon {
                iconTile(icon, tint: tint)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Theme.textPrimary)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
            }
        }
    }

    private func valueRow(
        icon: String,
        title: String,
        value: String,
        tint: Color
    ) -> some View {
        HStack(spacing: 12) {
            iconTile(icon, tint: tint)
            Text(title)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.textPrimary)
                .layoutPriority(1)
            Spacer(minLength: 8)
            Text(value)
                .font(.system(size: 13.5, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(1)
                .truncationMode(.middle)
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
    }

    private var libraryFooterText: String {
        if let error = library.refreshError {
            return "Last refresh failed: \(error)"
        }
        let albumCount = library.albums.count
        let songCount = library.songs.count
        if albumCount > 0 || songCount > 0 {
            return "\(albumCount) albums and \(songCount) songs loaded in this session."
        }
        return "Library data is loaded when you open a tab and kept in memory for fast switching."
    }

    private var libraryFooterColor: Color {
        library.refreshError == nil ? Theme.textTertiary : .orange
    }
}
