import Foundation

/// App-level presentation state shared by tabs so Now Playing can be opened
/// from any mini player or auto-opened when the first track starts.
@MainActor
final class AppNavigation: ObservableObject {
    @Published var showNowPlaying = false
    @Published var selectedTab: AppTab = .home
}
