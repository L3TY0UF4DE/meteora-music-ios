import SwiftUI

/// The queue as seen from Now Playing: current track, then everything still
/// coming up. Tapping an upcoming row jumps playback there and closes the sheet.
struct QueueSheetView: View {
    @EnvironmentObject private var player: AudioPlayer
    @Environment(\.dismiss) private var dismiss

    private var upcomingIndices: [Int] {
        guard player.index + 1 < player.queue.count else { return [] }
        return Array((player.index + 1)..<player.queue.count)
    }

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 0) {
                header

                if let current = player.currentItem {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            eyebrow("NOW PLAYING")
                            QueueTrackRow(
                                item: current,
                                index: player.index,
                                isCurrent: true,
                                artworkURL: player.artworkURL(itemID: current.artworkItemID, maxHeight: 180)
                            )
                            .padding(.top, 8)
                            .padding(.bottom, 20)

                            if upcomingIndices.isEmpty {
                                Text("Nothing else queued.")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(.white.opacity(0.48))
                                    .frame(maxWidth: .infinity, alignment: .center)
                                    .padding(.top, 20)
                            } else {
                                eyebrow("UP NEXT  ·  \(upcomingIndices.count)")
                                VStack(spacing: 0) {
                                    ForEach(upcomingIndices, id: \.self) { index in
                                        let item = player.queue[index]
                                        Button {
                                            player.jumpToQueueIndex(index)
                                            dismiss()
                                        } label: {
                                            QueueTrackRow(
                                                item: item,
                                                index: index,
                                                isCurrent: false,
                                                artworkURL: player.artworkURL(itemID: item.artworkItemID, maxHeight: 180)
                                            )
                                            .padding(.horizontal, 4)
                                            .contentShape(Rectangle())
                                        }
                                        .buttonStyle(.plain)

                                        if index != upcomingIndices.last {
                                            Divider()
                                                .overlay(Theme.hairline)
                                                .padding(.leading, 58)
                                        }
                                    }
                                }
                                .padding(.top, 8)
                                .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                            }

                            Text("Tap a track to jump to it in the queue.")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(.white.opacity(0.34))
                                .frame(maxWidth: .infinity, alignment: .center)
                                .padding(.top, 16)
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 28)
                    }
                } else {
                    StateView(
                        symbol: "music.note",
                        title: "The Queue Is Empty",
                        message: "Pick a track from your library to start listening."
                    )
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Queue")
                    .font(.system(size: 23, weight: .bold))
                    .foregroundStyle(.white)
                Text("\(player.queue.count) \(player.queue.count == 1 ? "track" : "tracks") · \(upcomingIndices.count) up next")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer(minLength: 8)
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white.opacity(0.85))
                    .frame(width: 36, height: 36)
                    .background(.white.opacity(0.10), in: Circle())
                    .overlay {
                        Circle().strokeBorder(.white.opacity(0.12), lineWidth: 0.8)
                    }
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close queue")
        }
        .padding(.horizontal, 20)
        .padding(.top, 22)
        .padding(.bottom, 14)
    }

    private func eyebrow(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10.5, weight: .bold))
            .tracking(1.4)
            .foregroundStyle(Theme.accentBright.opacity(0.9))
    }
}

private struct QueueTrackRow: View {
    let item: MediaItem
    let index: Int
    let isCurrent: Bool
    let artworkURL: URL?

    private var stats: String? {
        let duration = Fmt.time(item.duration)
        let subtitle = item.artistAlbumLine ?? "Unknown artist"
        return "\(subtitle) · \(duration)"
    }

    var body: some View {
        HStack(spacing: 12) {
            ArtworkView(url: artworkURL, size: 42, cornerRadius: 9)
                .shadow(color: .black.opacity(0.25), radius: 5, y: 2)

            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                    .font(.system(size: 14.5, weight: isCurrent ? .semibold : .medium))
                    .foregroundStyle(isCurrent ? Theme.accentBright : .white)
                    .lineLimit(1)
                Text(stats ?? "")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            if isCurrent {
                Image(systemName: "waveform")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.accentBright)
            } else {
                Text("\(index + 1)")
                    .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.32))
                    .frame(minWidth: 18, alignment: .trailing)
            }
        }
        .padding(.vertical, 10)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(isCurrent ? "Now playing" : "Up next"), \(item.name), \(stats ?? "")")
    }
}
