import SwiftUI

struct WhatsNewView: View {
    let info: IOSWhatsNewInfo
    let onDismiss: () -> Void
    let onDisable: () -> Void

    private var bullets: [String] {
        IOSWhatsNewDigest.bullets(from: info.notes)
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.60)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    ZStack {
                        Circle().fill(Theme.accent.opacity(0.26))
                        Image(systemName: "sparkles")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(Theme.accentBright)
                    }
                    .frame(width: 44, height: 44)
                    .overlay {
                        Circle().strokeBorder(.white.opacity(0.16), lineWidth: 0.8)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text("WHAT'S NEW")
                            .font(.system(size: 10.5, weight: .semibold))
                            .tracking(1.5)
                            .foregroundStyle(.white.opacity(0.50))
                        Text("Meteora Music \(info.version)")
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }

                    Spacer(minLength: 8)

                    Button {
                        onDismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 34, height: 34)
                            .background(.white.opacity(0.09), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Close What's New")
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 16)

                Rectangle()
                    .fill(.white.opacity(0.10))
                    .frame(height: 1)

                ScrollView {
                    VStack(alignment: .leading, spacing: 11) {
                        ForEach(bullets.indices, id: \.self) { index in
                            HStack(alignment: .firstTextBaseline, spacing: 9) {
                                Text("•")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(Theme.accentBright)
                                Text(inlineMarkdown(bullets[index]))
                                    .font(.system(size: 14.5))
                                    .foregroundStyle(.white.opacity(0.82))
                                    .lineSpacing(3)
                            }
                        }
                    }
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 22)
                    .padding(.top, 18)
                    .padding(.bottom, 22)
                }
                .frame(maxHeight: .infinity)

                Rectangle()
                    .fill(.white.opacity(0.10))
                    .frame(height: 1)

                VStack(spacing: 8) {
                    HStack(spacing: 10) {
                        if let url = info.releaseURL {
                            Link("View more details on GitHub", destination: url)
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(Theme.accentBright)
                        }

                        Spacer(minLength: 8)

                        Button("Continue") {
                            onDismiss()
                        }
                        .buttonStyle(PrimaryPillButtonStyle())
                    }

                    Button("Don't show again") {
                        onDisable()
                    }
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.48))
                    .buttonStyle(.plain)
                    .padding(.vertical, 4)
                    .accessibilityHint("Stop showing automatic release notes after updates. You can turn this back on in Settings.")
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
            }
            .frame(maxWidth: 390, maxHeight: 570)
            .background(
                LinearGradient(
                    colors: [
                        Color(red: 0.20, green: 0.13, blue: 0.36),
                        Color(red: 0.085, green: 0.055, blue: 0.16)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: 26, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .strokeBorder(.white.opacity(0.16), lineWidth: 0.8)
            }
            .shadow(color: .black.opacity(0.45), radius: 26, y: 14)
            .padding(.horizontal, 22)
            .padding(.vertical, 24)
        }
        .accessibilityElement(children: .contain)
    }

    private func inlineMarkdown(_ text: String) -> AttributedString {
        (try? AttributedString(
            markdown: text,
            options: AttributedString.MarkdownParsingOptions(
                interpretedSyntax: .inlineOnlyPreservingWhitespace
            )
        )) ?? AttributedString(text)
    }
}

private enum IOSWhatsNewDigest {
    /// Show only the short release highlights. The full release page carries
    /// checksums, signing details and installation notes.
    static func bullets(from notes: String) -> [String] {
        let lines = notes
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }

        var bullets = bulletsUnderWhatsNewHeading(in: lines)
        if bullets.isEmpty {
            bullets = firstBulletGroup(in: lines)
        }

        if let egg = lines.first(where: { $0.lowercased().contains("easter egg") }),
           !bullets.contains(where: { $0.lowercased().contains("easter egg") }) {
            bullets.append(egg)
        }

        if bullets.isEmpty, let first = lines.first(where: { !$0.isEmpty }) {
            bullets.append(first.replacingOccurrences(of: "**", with: ""))
        }

        return bullets
    }

    private static func bulletsUnderWhatsNewHeading(in lines: [String]) -> [String] {
        var result: [String] = []
        var inSection = false

        for line in lines {
            let lower = line.lowercased().replacingOccurrences(of: "’", with: "'")
            if lower.contains("what's new") || lower.contains("whats new") {
                inSection = true
                continue
            }
            guard inSection else { continue }

            if line.hasPrefix("- ") || line.hasPrefix("* ") {
                result.append(String(line.dropFirst(2)))
            } else if !line.isEmpty && !result.isEmpty {
                break
            }
        }
        return result
    }

    private static func firstBulletGroup(in lines: [String]) -> [String] {
        var result: [String] = []
        var started = false

        for line in lines {
            if line.hasPrefix("- ") || line.hasPrefix("* ") {
                started = true
                result.append(String(line.dropFirst(2)))
            } else if started && !line.isEmpty {
                break
            }
        }
        return result
    }
}
