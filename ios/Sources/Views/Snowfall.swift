import SwiftUI
import Foundation

/// Session-only switch for the Christmas snowfall. The splash always shows
/// snow; this lets you bring it back from Now Playing afterwards.
@MainActor
final class SnowState: ObservableObject {
    @Published var isEnabled = false

    func toggle() {
        isEnabled.toggle()
    }
}

/// Lightweight, self-contained snowfall drawn with SwiftUI Canvas. No image
/// assets, no external packages and no views per snowflake.
struct SnowfallView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { timeline in
            Canvas { context, size in
                draw(in: &context, size: size, time: timeline.date.timeIntervalSinceReferenceDate)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func draw(in context: inout GraphicsContext, size: CGSize, time: TimeInterval) {
        let width = max(size.width, 1)
        let height = max(size.height, 1)
        let travel = height + 96
        let time = CGFloat(time)
        let scale = max(0.78, min(1.5, min(width / 393, height / 852)))

        for particle in SnowfallField.particles {
            let y = (particle.y * travel + time * particle.fallSpeed)
                .truncatingRemainder(dividingBy: travel) - 48
            let sway = CGFloat(sin(
                Double(time) * Double(particle.swayFrequency) + Double(particle.phase)
            ))
            let x = particle.x * width + sway * particle.swayAmplitude
            let radius = particle.radius * scale

            if particle.isFlake {
                var path = Path()
                let rotation = time * particle.spin + particle.phase
                for arm in 0..<3 {
                    let angle = rotation + CGFloat(arm) * .pi / 3
                    let dx = cos(angle) * radius
                    let dy = sin(angle) * radius
                    path.move(to: CGPoint(x: x - dx, y: y - dy))
                    path.addLine(to: CGPoint(x: x + dx, y: y + dy))
                }
                context.stroke(
                    path,
                    with: .color(.white.opacity(particle.opacity)),
                    style: StrokeStyle(lineWidth: 1.05 * scale, lineCap: .round)
                )
                let heart = radius * 0.24
                context.fill(
                    Path(ellipseIn: CGRect(x: x - heart, y: y - heart, width: heart * 2, height: heart * 2)),
                    with: .color(.white.opacity(particle.opacity))
                )
            } else {
                let halo = radius * 2.5
                context.fill(
                    Path(ellipseIn: CGRect(x: x - halo / 2, y: y - halo / 2, width: halo, height: halo)),
                    with: .color(.white.opacity(particle.opacity * 0.15))
                )
                context.fill(
                    Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)),
                    with: .color(.white.opacity(particle.opacity))
                )
            }
        }
    }
}

private enum SnowfallField {
    struct Particle {
        let x: CGFloat
        let y: CGFloat
        let radius: CGFloat
        let fallSpeed: CGFloat
        let swayAmplitude: CGFloat
        let swayFrequency: CGFloat
        let phase: CGFloat
        let opacity: Double
        let spin: CGFloat
        let isFlake: Bool
    }

    static let particles: [Particle] = (0..<64).map { index in
        func fraction(_ salt: Double) -> Double {
            let value = sin(Double(index) * 12.9898 + salt * 78.233) * 43758.5453
            return value - floor(value)
        }

        let isFlake = index % 6 == 0
        let baseRadius = 0.9 + pow(fraction(1.0), 1.6) * 2.0
        return Particle(
            x: CGFloat(fraction(2.0)),
            y: CGFloat(fraction(3.0)),
            radius: isFlake ? baseRadius + 1.0 : baseRadius,
            fallSpeed: CGFloat(15 + fraction(4.0) * 30),
            swayAmplitude: CGFloat(8 + fraction(5.0) * 22),
            swayFrequency: CGFloat(0.35 + fraction(6.0) * 0.75),
            phase: CGFloat(fraction(7.0) * Double.pi * 2),
            opacity: 0.38 + fraction(8.0) * 0.5,
            spin: CGFloat((fraction(9.0) - 0.5) * 0.5),
            isFlake: isFlake
        )
    }
}

/// The one-time thank-you note shown after the splash on the first launch
/// following this Christmas update.
struct HolidayGreetingView: View {
    let onDismiss: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.58)
                .ignoresSafeArea()

            SnowfallView()

            VStack(spacing: 16) {
                Image(systemName: "snowflake")
                    .font(.system(size: 27, weight: .semibold))
                    .foregroundStyle(Theme.accentBright)
                    .frame(width: 58, height: 58)
                    .background(
                        Theme.accentGradient.opacity(0.28),
                        in: Circle()
                    )
                    .overlay {
                        Circle().strokeBorder(.white.opacity(0.17), lineWidth: 0.8)
                    }
                    .accessibilityHidden(true)

                Text("Merry Christmas\nand Happy New Year!")
                    .font(.system(size: 27, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)

                VStack(spacing: 7) {
                    Text("Thank you so much for trying out my project — it means the world to me!")
                    Text("I wish you all good health and a wonderful 2027.")
                    Text("See you in the new year!")
                }
                .font(.system(size: 15.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.80))
                .multilineTextAlignment(.center)

                Text("— L3TY0UF4DE, aka Thomas Wiebe")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.accentBright)
                    .multilineTextAlignment(.center)

                Button {
                    onDismiss()
                } label: {
                    Text("Continue")
                        .font(.system(size: 15, weight: .semibold))
                        .frame(maxWidth: .infinity, minHeight: 46)
                }
                .buttonStyle(PrimaryPillButtonStyle())
                .padding(.top, 4)
            }
            .padding(.horizontal, 25)
            .padding(.vertical, 25)
            .frame(maxWidth: 370)
            .background(
                LinearGradient(
                    colors: [
                        Color(red: 0.20, green: 0.12, blue: 0.36),
                        Color(red: 0.09, green: 0.055, blue: 0.16)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: 28, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .strokeBorder(.white.opacity(0.15), lineWidth: 0.8)
            }
            .shadow(color: .black.opacity(0.45), radius: 28, y: 14)
            .padding(.horizontal, 24)
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Merry Christmas and Happy New Year! Thank you so much for trying out my project — it means the world to me! I wish you all good health and a wonderful 2027. See you in the new year! — L3TY0UF4DE, aka Thomas Wiebe")
        }
    }
}
