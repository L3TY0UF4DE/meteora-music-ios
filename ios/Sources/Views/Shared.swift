import SwiftUI
import UIKit

/// Static, lightweight ambient backdrop. Two radial glows layered over a deep
/// aubergine gradient give every tab the same finished, cohesive atmosphere
/// without live blur passes.
struct AppBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.085, green: 0.055, blue: 0.155),
                    Color(red: 0.030, green: 0.026, blue: 0.052),
                    Color(red: 0.016, green: 0.014, blue: 0.030)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            RadialGradient(
                colors: [Theme.accent.opacity(0.22), .clear],
                center: UnitPoint(x: 0.95, y: 0.02),
                startRadius: 8,
                endRadius: 430
            )

            RadialGradient(
                colors: [Theme.pink.opacity(0.065), .clear],
                center: UnitPoint(x: 0.02, y: 0.62),
                startRadius: 0,
                endRadius: 360
            )
        }
        .ignoresSafeArea()
    }
}

// MARK: - Surfaces and buttons

struct CardSurface: ViewModifier {
    var radius: CGFloat = 22

    func body(content: Content) -> some View {
        content.background {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.085),
                            Color.white.opacity(0.032)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.16), Color.white.opacity(0.045)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 0.8
                        )
                }
        }
    }
}

extension View {
    func cardSurface(radius: CGFloat = 22) -> some View {
        modifier(CardSurface(radius: radius))
    }
}

struct PrimaryPillButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(.white)
            .frame(minHeight: 48)
            .padding(.horizontal, 20)
            .background(Theme.accentGradient, in: Capsule())
            .overlay {
                Capsule().strokeBorder(.white.opacity(0.18), lineWidth: 0.7)
            }
            .shadow(color: Color.black.opacity(0.28), radius: 12, y: 6)
            .opacity(configuration.isPressed ? 0.82 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct GlassPillButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(.white)
            .frame(minHeight: 48)
            .padding(.horizontal, 20)
            .background(Color.white.opacity(0.085), in: Capsule())
            .overlay {
                Capsule().strokeBorder(.white.opacity(0.13), lineWidth: 0.8)
            }
            .opacity(configuration.isPressed ? 0.72 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct PressableCardButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.86 : 1)
            .scaleEffect(configuration.isPressed ? 0.975 : 1)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

// MARK: - State placeholders

struct StateView: View {
    let symbol: String
    let title: String
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: 18) {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Theme.accent.opacity(0.34), Theme.accent.opacity(0.07)],
                            center: .center,
                            startRadius: 2,
                            endRadius: 44
                        )
                    )
                    .frame(width: 88, height: 88)
                Circle()
                    .strokeBorder(.white.opacity(0.12), lineWidth: 0.8)
                    .frame(width: 88, height: 88)
                Image(systemName: symbol)
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(Theme.accentBright)
            }

            VStack(spacing: 7) {
                Text(title)
                    .font(.system(size: 21, weight: .bold))
                    .multilineTextAlignment(.center)
                Text(message)
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(PrimaryPillButtonStyle())
                    .padding(.top, 2)
            }
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct LoadingStateView: View {
    let title: String

    var body: some View {
        VStack(spacing: 16) {
            ProgressView()
                .controlSize(.large)
                .tint(Theme.accentBright)
            Text(title)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Artwork and library cards

/// Square artwork backed by the shared, downsampling image cache. The static
/// placeholder avoids a spinner per row while a fast scroll is loading images.
struct ArtworkView: View {
    let url: URL?
    var size: CGFloat
    var cornerRadius: CGFloat = 8
    var symbol: String = "music.note"

    @Environment(\.displayScale) private var displayScale
    @State private var image: UIImage?

    init(
        url: URL?,
        size: CGFloat,
        cornerRadius: CGFloat = 8,
        symbol: String = "music.note"
    ) {
        self.url = url
        self.size = size
        self.cornerRadius = cornerRadius
        self.symbol = symbol
    }

    private var maxPixelSize: Int {
        min(max(Int((size * displayScale).rounded(.up)), 64), 1200)
    }

    var body: some View {
        ZStack {
            placeholder
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            }
        }
        .frame(width: size, height: size)
        .clipped()
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(.white.opacity(0.09), lineWidth: 0.8)
        }
        .task(id: url) {
            guard let url else {
                image = nil
                return
            }
            let pixelSize = maxPixelSize
            if let cached = ArtworkLoader.shared.cachedImage(for: url, maxPixelSize: pixelSize) {
                image = cached
                return
            }
            image = nil
            let loaded = await ArtworkLoader.shared.image(for: url, maxPixelSize: pixelSize)
            guard !Task.isCancelled else { return }
            image = loaded
        }
    }

    private var placeholder: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.23, green: 0.14, blue: 0.40),
                    Color(red: 0.07, green: 0.055, blue: 0.12)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Circle()
                .fill(.white.opacity(0.05))
                .frame(width: size * 0.72, height: size * 0.72)
                .offset(x: size * 0.22, y: -size * 0.22)
            Image(systemName: symbol)
                .font(.system(size: size * 0.28, weight: .semibold))
                .foregroundStyle(.white.opacity(0.36))
        }
    }
}

struct SectionTitle: View {
    let title: String
    var detail: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Theme.textPrimary)
            Spacer(minLength: 4)
            if let detail {
                Text(detail)
                    .font(.system(size: 12.5, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(Theme.textTertiary)
            }
        }
    }
}

struct AlbumCard: View {
    let album: MediaItem
    let client: JellyfinClient?
    var width: CGFloat = 142

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            ZStack(alignment: .bottomLeading) {
                ArtworkView(
                    url: client?.imageURL(
                        itemID: album.id,
                        maxHeight: Int(max(360, width * 2.8))
                    ),
                    size: width,
                    cornerRadius: 16
                )
                .shadow(color: .black.opacity(0.32), radius: 10, y: 5)

                if let year = album.productionYear {
                    Text(String(year))
                        .font(.system(size: 10.5, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(.white.opacity(0.92))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(.black.opacity(0.38), in: Capsule())
                        .padding(8)
                }
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(album.name)
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    // Reserve both title lines so one-line and two-line
                    // albums have identical tile heights (and covers align).
                    .lineLimit(2, reservesSpace: true)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                Text(album.artistLine ?? "Unknown artist")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
            }
        }
        .frame(width: width, alignment: .leading)
        .contentShape(Rectangle())
    }
}

struct ArtistCircle: View {
    let artist: MediaItem
    let client: JellyfinClient?
    var size: CGFloat = 84

    var body: some View {
        VStack(spacing: 9) {
            ArtworkView(
                url: client?.imageURL(itemID: artist.id, maxHeight: Int(size * 2.6)),
                size: size,
                cornerRadius: size / 2,
                symbol: "music.mic"
            )
            .shadow(color: .black.opacity(0.32), radius: 9, y: 5)

            Text(artist.name)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .frame(width: max(size, 94), alignment: .top)
        }
        .frame(width: max(size, 94), alignment: .top)
        .contentShape(Rectangle())
    }
}

struct StatsBadge: View {
    let stats: AudioStats

    var body: some View {
        HStack(spacing: 6) {
            if let bitrate = stats.bitrateText {
                Text(bitrate)
            }
            if stats.bitrateText != nil && stats.sampleRateText != nil {
                Text("·")
            }
            if let sampleRate = stats.sampleRateText {
                Text(sampleRate)
            }
        }
        .font(.system(size: 11.5, weight: .medium))
        .monospacedDigit()
        .foregroundStyle(Theme.textSecondary)
    }
}

/// Fidelity details presented as a compact product feature card rather than a
/// raw debug grid: codec + resolution on the first line, bitrate + channels on
/// the second. All five values remain visible.
struct AudioQualityCard: View {
    let stats: AudioStats

    private var title: String {
        let parts = [stats.codecText, stats.resolutionText].compactMap { $0 }
        return parts.isEmpty ? "Audio quality" : parts.joined(separator: " · ")
    }

    private var detail: String {
        let parts = [stats.bitrateText, stats.channelsText].compactMap { $0 }
        return parts.isEmpty ? "Details unavailable" : parts.joined(separator: " · ")
    }

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Theme.accent.opacity(0.45), Theme.accentSoft.opacity(0.28)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(.white.opacity(0.14), lineWidth: 0.7)
                Image(systemName: "waveform")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
            }
            .frame(width: 38, height: 38)

            VStack(alignment: .leading, spacing: 2) {
                Text("AUDIO QUALITY")
                    .font(.system(size: 9.5, weight: .semibold))
                    .tracking(0.9)
                    .foregroundStyle(.white.opacity(0.48))
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
                Text(detail)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white.opacity(0.58))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.white.opacity(0.075), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(.white.opacity(0.08), lineWidth: 0.8)
        }
    }
}

struct PlaybackErrorBanner: View {
    let message: String
    let onRetry: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            ZStack {
                Circle()
                    .fill(Color.orange.opacity(0.18))
                    .frame(width: 30, height: 30)
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.orange)
            }

            VStack(alignment: .leading, spacing: 7) {
                Text(message)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.white.opacity(0.88))
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 16) {
                    Button("Try Again", action: onRetry)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(Theme.accentBright)
                    Button("Dismiss", action: onDismiss)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                }
                .buttonStyle(.plain)
            }

            Spacer(minLength: 0)
        }
        .padding(12)
        .background(Theme.surface.opacity(0.98), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.orange.opacity(0.28), lineWidth: 0.8)
        }
    }
}
