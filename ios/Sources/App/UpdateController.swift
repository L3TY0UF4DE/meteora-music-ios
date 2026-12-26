import Foundation
import SwiftUI

struct IOSUpdateInfo: Equatable {
    let tag: String
    let version: String
    let name: String
    let notes: String
    let releaseURL: URL?
}

struct IOSWhatsNewInfo: Identifiable, Equatable {
    let id = UUID()
    let version: String
    let name: String
    let notes: String
    let releaseURL: URL?
}

struct IOSUpdateAlert: Identifiable {
    enum Kind {
        case available(IOSUpdateInfo)
        case message(title: String, body: String)
    }

    let id = UUID()
    let kind: Kind
}

/// Checks the public GitHub releases for the iOS repo. iOS cannot install a
/// re-signed IPA itself, so an available update opens its release page.
@MainActor
final class IOSUpdateController: ObservableObject {
    @Published var alert: IOSUpdateAlert?
    @Published private(set) var isChecking = false
    @Published var whatsNew: IOSWhatsNewInfo?

    private static let latestReleaseURL = URL(
        string: "https://api.github.com/repos/L3TY0UF4DE/meteora-music-ios/releases/latest"
    )!
    private static let skippedUpdateKey = "meteora.skippedUpdateTag"
    private static let lastAutomaticCheckKey = "meteora.lastAutomaticUpdateCheck"
    private static let lastSeenWhatsNewKey = "meteora.lastSeenWhatsNewVersion"
    private static let automaticCheckInterval: TimeInterval = 24 * 60 * 60

    private var whatsNewFetchInFlight = false

    var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    /// Runs after the splash. At most one automatic check is made per day.
    func checkForUpdatesAutomatically() {
        guard !isChecking else { return }
        let defaults = UserDefaults.standard
        let now = Date().timeIntervalSince1970
        let lastCheck = defaults.double(forKey: Self.lastAutomaticCheckKey)
        guard now - lastCheck >= Self.automaticCheckInterval else { return }
        defaults.set(now, forKey: Self.lastAutomaticCheckKey)
        checkForUpdates(manual: false)
    }

    /// User-initiated check from Settings.
    func checkForUpdates(manual: Bool) {
        guard !isChecking else { return }
        isChecking = true

        Task { [weak self] in
            guard let self else { return }
            defer { self.isChecking = false }
            do {
                let info = try await self.fetchLatestUpdate()
                guard let current = SemanticVersion(self.currentVersion),
                      let latest = SemanticVersion(info.version) else {
                    if manual {
                        self.alert = IOSUpdateAlert(kind: .message(
                            title: "Couldn't Check for Updates",
                            body: "The app version isn't in a format I can compare."
                        ))
                    }
                    return
                }

                if latest > current {
                    if !manual,
                       UserDefaults.standard.string(forKey: Self.skippedUpdateKey) == info.tag {
                        return
                    }
                    self.alert = IOSUpdateAlert(kind: .available(info))
                } else if manual {
                    self.alert = IOSUpdateAlert(kind: .message(
                        title: "You're Up to Date",
                        body: "Meteora Music \(self.currentVersion) is the latest version."
                    ))
                }
            } catch {
                if manual {
                    self.alert = IOSUpdateAlert(kind: .message(
                        title: "Couldn't Check for Updates",
                        body: error.localizedDescription
                    ))
                }
            }
        }
    }

    func deferUpdate(_ info: IOSUpdateInfo) {
        UserDefaults.standard.set(info.tag, forKey: Self.skippedUpdateKey)
        alert = nil
    }

    func dismissAlert() {
        alert = nil
    }

    /// First launch of a new version: fetch the matching release notes and
    /// show the What's New card.
    func presentWhatsNewIfNeededAfterLaunch() {
        guard whatsNew == nil, !whatsNewFetchInFlight else { return }
        guard SettingsKeys.shouldShowAutomaticWhatsNew else { return }
        guard UserDefaults.standard.string(forKey: Self.lastSeenWhatsNewKey) != currentVersion else { return }
        whatsNewFetchInFlight = true

        Task { [weak self] in
            guard let self else { return }
            defer { self.whatsNewFetchInFlight = false }
            do {
                let info = try await self.fetchLatestUpdate()
                guard let latest = SemanticVersion(info.version),
                      let current = SemanticVersion(self.currentVersion),
                      !(latest < current), !(current < latest) else { return }

                UserDefaults.standard.set(self.currentVersion, forKey: Self.lastSeenWhatsNewKey)
                guard !info.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
                self.whatsNew = IOSWhatsNewInfo(
                    version: info.version,
                    name: info.name,
                    notes: info.notes,
                    releaseURL: info.releaseURL
                )
            } catch {
                // Offline or rate-limited: leave the marker unset and retry on
                // the next launch.
            }
        }
    }

    /// Manual Settings action: show the latest release's What's New.
    func showWhatsNew() {
        guard whatsNew == nil, !whatsNewFetchInFlight else { return }
        whatsNewFetchInFlight = true

        Task { [weak self] in
            guard let self else { return }
            defer { self.whatsNewFetchInFlight = false }
            do {
                let info = try await self.fetchLatestUpdate()
                guard !info.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                    self.alert = IOSUpdateAlert(kind: .message(
                        title: "What's New",
                        body: "The latest release doesn't have release notes."
                    ))
                    return
                }
                self.whatsNew = IOSWhatsNewInfo(
                    version: info.version,
                    name: info.name,
                    notes: info.notes,
                    releaseURL: info.releaseURL
                )
            } catch {
                self.alert = IOSUpdateAlert(kind: .message(
                    title: "Couldn't Load What's New",
                    body: error.localizedDescription
                ))
            }
        }
    }

    func dismissWhatsNew() {
        whatsNew = nil
    }

    /// "Don't show again": stop the automatic card for this and future
    /// versions. The menu/Settings action can still open release notes.
    func disableAutomaticWhatsNew() {
        UserDefaults.standard.set(false, forKey: SettingsKeys.automaticWhatsNew)
        UserDefaults.standard.set(currentVersion, forKey: Self.lastSeenWhatsNewKey)
        whatsNew = nil
    }

    private func fetchLatestUpdate() async throws -> IOSUpdateInfo {
        var request = URLRequest(url: Self.latestReleaseURL)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("MeteoraMusic-iOS", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 15

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw UpdateError.badResponse
        }

        let release = try JSONDecoder().decode(GitHubRelease.self, from: data)
        guard let parsed = SemanticVersion(release.tagName) else {
            throw UpdateError.badVersion
        }

        return IOSUpdateInfo(
            tag: release.tagName,
            version: parsed.displayString,
            name: release.name ?? "Meteora Music \(parsed.displayString)",
            notes: release.body ?? "",
            releaseURL: release.htmlURL.flatMap(URL.init(string:))
        )
    }
}

private enum UpdateError: LocalizedError {
    case badResponse
    case badVersion

    var errorDescription: String? {
        switch self {
        case .badResponse: return "GitHub didn't return a valid release response."
        case .badVersion: return "The latest release has a version I can't compare."
        }
    }
}

private struct GitHubRelease: Decodable {
    let tagName: String
    let name: String?
    let body: String?
    let htmlURL: String?

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case name
        case body
        case htmlURL = "html_url"
    }
}

/// A small numeric-version parser that accepts tags such as
/// `v1.2.2-christmas-unsigned` and versions such as `1.4`.
struct SemanticVersion: Comparable {
    let parts: [Int]

    init?(_ raw: String) {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("v") || text.hasPrefix("V") {
            text.removeFirst()
        }
        let numeric = text.prefix { $0.isNumber || $0 == "." }
        let components = numeric.split(separator: ".", omittingEmptySubsequences: false)
        guard !components.isEmpty else { return nil }
        let numbers = components.compactMap { Int($0) }
        guard numbers.count == components.count else { return nil }
        parts = numbers
    }

    var displayString: String {
        parts.map(String.init).joined(separator: ".")
    }

    static func < (lhs: SemanticVersion, rhs: SemanticVersion) -> Bool {
        let count = max(lhs.parts.count, rhs.parts.count)
        for index in 0..<count {
            let left = index < lhs.parts.count ? lhs.parts[index] : 0
            let right = index < rhs.parts.count ? rhs.parts[index] : 0
            if left != right { return left < right }
        }
        return false
    }
}
