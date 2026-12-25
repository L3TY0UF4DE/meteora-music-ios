import SwiftUI

struct MiniPlayer: View {
    let client: JellyfinClient?
    var onTap: () -> Void

    @EnvironmentObject private var player: AudioPlayer

    private let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)

    private var artworkURL: URL? {
        guard let item = player.currentItem else { return nil }
        return client?.imageURL(itemID: item.artworkItemID, maxHeight: 180)
    }

    var body: some View {
        HStack(spacing: 0) {
            // The whole left side — artwork, titles, and the empty space up to
            // the transport buttons — is one hit target.
            Button(action: onTap) {
                HStack(spacing: 11) {
                    ArtworkView(url: artworkURL, size: 42, cornerRadius: 10)
                        .shadow(color: .black.opacity(0.3), radius: 5, y: 3)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(player.currentItem?.name ?? "")
                            .font(.system(size: 14.5, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text(player.currentItem?.artistLine ?? "")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.white.opacity(0.56))
                            .lineLimit(1)
                    }

                    Spacer(minLength: 0)
                }
                .padding(.leading, 12)
                .padding(.vertical, 9)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens Now Playing")
            .accessibilityIdentifier("mini-player-open")

            Button {
                player.togglePlayPause()
            } label: {
                Group {
                    if player.isBuffering {
                        ProgressView()
                            .controlSize(.small)
                            .tint(.white)
                    } else {
                        Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .offset(x: player.isPlaying ? 0 : 1)
                    }
                }
                .frame(width: 42, height: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(player.isPlaying ? "Pause" : "Play")

            Button {
                player.next()
            } label: {
                Image(systemName: "forward.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .frame(width: 38, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!player.hasNext)
            .opacity(player.hasNext ? 1 : 0.28)
            .accessibilityLabel("Next track")
            .padding(.trailing, 5)
        }
        .foregroundStyle(.white)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.175, green: 0.125, blue: 0.29),
                    Color(red: 0.08, green: 0.065, blue: 0.14)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: shape
        )
        .overlay(alignment: .bottom) {
            MiniPlayerProgressBar()
                .padding(.horizontal, 14)
                .padding(.bottom, 5)
        }
        .clipShape(shape)
        .overlay {
            shape.strokeBorder(
                LinearGradient(
                    colors: [.white.opacity(0.20), .white.opacity(0.06)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 0.8
            )
        }
        .shadow(color: .black.opacity(0.42), radius: 16, y: 8)
        .contentShape(Rectangle())
        .highPriorityGesture(
            DragGesture(minimumDistance: 24)
                .onEnded { value in
                    let dx = value.translation.width
                    let dy = value.translation.height
                    guard abs(dx) >= 40, abs(dx) > abs(dy) * 1.2 else { return }
                    if dx > 0 {
                        player.next()
                    } else {
                        player.previous()
                    }
                }
        )
        .accessibilityHint("Tap to open Now Playing. Swipe right for the next track or left for the previous track.")
    }
}

private struct MiniPlayerProgressBar: View {
    @EnvironmentObject private var clock: PlaybackClock

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.10))
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [Theme.accentBright, Theme.accent],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(
                        width: clock.progress > 0
                            ? max(4, proxy.size.width * clock.progress)
                            : 0
                    )
            }
        }
        .frame(height: 2.5)
        .accessibilityHidden(true)
    }
}


/// Extra scrollable space so the last row can clear the mini player.
/// The tab scaffold supplies the player as a bottom safe-area inset; these
/// scroll views don't pick that extra inset up on iOS 26, so add an in-content
/// spacer (only while the mini player is actually visible).
struct MiniPlayerBottomSpacer: View {
    @EnvironmentObject private var player: AudioPlayer

    var body: some View {
        if player.currentItem != nil {
            Color.clear.frame(height: 70)
        }
    }
}
