import SwiftUI

private enum QueuePlacement {
    case playNext
    case afterCurrentAlbum
    case addToQueue
}

/// Context-menu actions shared by album cards and song rows. An album's full
/// track list is fetched before changing the queue, so Play Next always
/// enqueues the whole album in its normal order.
struct QueueMenuItems: View {
    var album: MediaItem? = nil
    var songs: [MediaItem] = []

    @EnvironmentObject private var player: AudioPlayer
    @EnvironmentObject private var navigation: AppNavigation
    @EnvironmentObject private var sessionStore: SessionStore

    var body: some View {
        Button { perform(.playNext) } label: {
            Label("Play Next", systemImage: "arrow.right.to.line")
        }
        Button { perform(.afterCurrentAlbum) } label: {
            Label("Play After Current Album", systemImage: "arrow.down.to.line")
        }
        Button { perform(.addToQueue) } label: {
            Label("Add to Queue", systemImage: "plus")
        }
    }

    private func perform(_ placement: QueuePlacement) {
        Task { @MainActor in
            var items = songs
            if items.isEmpty, let album, let client = sessionStore.client(),
               let userID = sessionStore.session?.userID {
                items = (try? await client.tracks(inAlbum: album.id, userID: userID)) ?? []
            }
            guard !items.isEmpty else { return }

            let openNowPlaying: Bool
            switch placement {
            case .playNext:
                openNowPlaying = player.playNext(items)
            case .afterCurrentAlbum:
                openNowPlaying = player.playAfterCurrentAlbum(items)
            case .addToQueue:
                openNowPlaying = player.addToQueue(items)
            }
            if openNowPlaying { navigation.showNowPlaying = true }
        }
    }
}
