import SwiftUI

struct LoginView: View {
    @EnvironmentObject private var sessionStore: SessionStore

    @State private var serverAddress = ""
    @State private var username = ""
    @State private var password = ""
    @State private var isConnecting = false
    @State private var errorMessage: String?
    @FocusState private var focused: Field?

    private enum Field {
        case server, username, password
    }

    private var canConnect: Bool {
        !isConnecting
            && !serverAddress.trimmingCharacters(in: .whitespaces).isEmpty
            && !username.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        ZStack {
            AppBackground()

            ScrollView {
                VStack(spacing: 24) {
                    header
                    formCard
                    if let errorMessage {
                        errorBanner(errorMessage)
                    }
                    connectButton
                    footnote
                }
                .padding(.horizontal, 22)
                .padding(.top, 18)
                .padding(.bottom, 34)
                .frame(maxWidth: 480)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
        }
    }

    // MARK: - Pieces

    private var header: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Theme.accent.opacity(0.30), Theme.accent.opacity(0.06), .clear],
                            center: .center,
                            startRadius: 12,
                            endRadius: 120
                        )
                    )
                    .frame(width: 240, height: 240)

                Image("MeteoraMusicLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(height: 186)
                    .accessibilityLabel("Meteora Music")
            }
            .frame(height: 204)

            Text("Your Jellyfin library, beautifully yours.")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 2)
    }

    private var formCard: some View {
        VStack(spacing: 0) {
            fieldRow(
                icon: "server.rack",
                title: "Server",
                isFocused: focused == .server
            ) {
                TextField("http://192.168.1.10:8096", text: $serverAddress)
                    .keyboardType(.URL)
                    .textContentType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($focused, equals: .server)
                    .submitLabel(.next)
                    .onSubmit { focused = .username }
            }

            rowDivider

            fieldRow(
                icon: "person.fill",
                title: "Username",
                isFocused: focused == .username
            ) {
                TextField("Username", text: $username)
                    .textContentType(.username)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($focused, equals: .username)
                    .submitLabel(.next)
                    .onSubmit { focused = .password }
            }

            rowDivider

            fieldRow(
                icon: "lock.fill",
                title: "Password",
                isFocused: focused == .password
            ) {
                SecureField("Password", text: $password)
                    .textContentType(.password)
                    .focused($focused, equals: .password)
                    .submitLabel(.go)
                    .onSubmit {
                        guard canConnect else { return }
                        Task { await connect() }
                    }
            }
        }
        .cardSurface(radius: 24)
    }

    private var rowDivider: some View {
        Divider()
            .overlay(Theme.hairline)
            .padding(.leading, 60)
    }

    private func fieldRow<Content: View>(
        icon: String,
        title: String,
        isFocused: Bool,
        @ViewBuilder content: () -> Content
    ) -> some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Theme.accent.opacity(isFocused ? 0.30 : 0.14))
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(.white.opacity(isFocused ? 0.18 : 0.06), lineWidth: 0.7)
                Image(systemName: icon)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(isFocused ? .white : Theme.accentBright)
            }
            .frame(width: 34, height: 34)

            VStack(alignment: .leading, spacing: 2) {
                Text(title.uppercased())
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(0.8)
                    .foregroundStyle(isFocused ? Theme.accentBright : Theme.textTertiary)
                content()
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(.white)
                    .tint(Theme.accentBright)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }

    private var connectButton: some View {
        Button {
            Task { await connect() }
        } label: {
            HStack(spacing: 8) {
                if isConnecting {
                    ProgressView()
                        .tint(.white)
                }
                Text(isConnecting ? "Connecting…" : "Connect")
                if !isConnecting {
                    Image(systemName: "arrow.right")
                        .font(.system(size: 13, weight: .bold))
                }
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(PrimaryPillButtonStyle())
        .disabled(!canConnect)
        .opacity(canConnect ? 1 : 0.45)
    }

    private var footnote: some View {
        VStack(spacing: 7) {
            HStack(spacing: 5) {
                Image(systemName: "lock.fill")
                Text("Token stored securely in your Keychain")
            }
            HStack(spacing: 5) {
                Image(systemName: "waveform")
                Text("Streams directly from your server")
            }
        }
        .font(.system(size: 11.5, weight: .medium))
        .foregroundStyle(Theme.textTertiary)
        .padding(.top, 2)
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.orange)
                .padding(.top, 1)
            Text(message)
                .font(.system(size: 13.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.88))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .background(Color.orange.opacity(0.10), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.orange.opacity(0.24), lineWidth: 0.8)
        }
    }

    // MARK: - Actions

    private func connect() async {
        guard canConnect else { return }

        errorMessage = nil
        focused = nil

        var address = serverAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !address.isEmpty else { return }
        if !address.lowercased().hasPrefix("http://") && !address.lowercased().hasPrefix("https://") {
            address = "http://" + address
        }
        while address.hasSuffix("/") { address.removeLast() }

        guard let url = URL(string: address), url.host != nil else {
            errorMessage = JellyfinError.invalidServerURL.localizedDescription
            return
        }

        isConnecting = true
        defer { isConnecting = false }

        do {
            let session = try await JellyfinClient.authenticate(
                serverURL: url,
                username: username.trimmingCharacters(in: .whitespacesAndNewlines),
                password: password,
                deviceID: sessionStore.deviceID
            )
            password = ""
            sessionStore.signIn(session)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
