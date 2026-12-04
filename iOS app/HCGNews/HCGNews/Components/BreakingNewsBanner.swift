import SwiftUI
import Accessibility
import NewsCore
import NewsAppModel

/// Breaking news: a compact inset card with a red "BREAKING" label and one headline at a time,
/// only from articles the publication explicitly flags as breaking. It stays quieter than the
/// featured story: a red label and edge, not a full-width red bar.
///
/// With several breaking stories it advances every 7 seconds, like the website, except
/// when Reduce Motion or VoiceOver is on, or the reader paused it. Pause/Play and Next are
/// always available (WCAG 2.2.2), and changes are announced politely to VoiceOver users only
/// when they step through manually.
struct BreakingNewsBanner: View {
    @Binding var carousel: BreakingCarousel
    let open: (ArticleSummary) -> Void

    static let interval: Duration = .seconds(7)

    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var paused = false
    /// False while the card is scrolled out of view: nothing moves where nobody can see it.
    @State private var onScreen = true

    /// Reduce Motion, or its development-fixture override (UI tests can't switch the system setting).
    private var reduceMotion: Bool { systemReduceMotion || MotionOverride.reduceMotion }

    private var autoAdvances: Bool { carousel.hasMultiple && !paused && !reduceMotion && !voiceOver && onScreen }

    var body: some View {
        if let current = carousel.current {
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
            layout {
                // The label and headline are one button, so everything the card shows is part of
                // what it announces ("Breaking: <headline>").
                Button { open(current) } label: {
                    layout {
                        Text((current.breaking?.label ?? "Breaking").uppercased())
                            .font(Typography.sans(.caption2, weight: .bold))
                            .tracking(0.5)
                            .foregroundStyle(Palette.onBreaking)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(Palette.breaking))
                            .fixedSize()
                        Text(current.headline)
                            .font(Typography.sans(.subheadline, weight: .semibold))
                            .foregroundStyle(Palette.primaryText)
                            .multilineTextAlignment(.leading)
                            .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .id(current.id)
                .transition(reduceMotion ? .identity : .opacity)
                .accessibilityLabel("Breaking: \(current.headline)")
                .accessibilityHint(carousel.hasMultiple ? "\(carousel.positionLabel). Opens the article." : "Opens the article.")
                if carousel.hasMultiple { controls }
            }
            .foregroundStyle(Palette.primaryText)
            .padding(.leading, 14)
            .padding(.trailing, carousel.hasMultiple ? 2 : 12)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.surface)
            .overlay(alignment: .leading) {
                Rectangle().fill(Palette.breaking).frame(width: 3).accessibilityHidden(true)
            }
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Palette.separator, lineWidth: 1))
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Breaking news")
            .accessibilityIdentifier("breaking-banner")
            .trackingScrollVisibility($onScreen)
            .task(id: TickerKey(id: current.id, running: autoAdvances)) {
                guard autoAdvances else { return }
                try? await Task.sleep(for: Self.interval)
                guard !Task.isCancelled else { return }
                withAnimation(.easeInOut(duration: 0.3)) { carousel.next() }
            }
        }
    }

    private struct TickerKey: Equatable { let id: ArticleID; let running: Bool }

    private var controls: some View {
        HStack(spacing: 0) {
            if !reduceMotion && !voiceOver {
                Button { paused.toggle() } label: {
                    Image(systemName: paused ? "play.fill" : "pause.fill").frame(minWidth: 44, minHeight: 44)
                }
                .accessibilityLabel(paused ? "Resume breaking headlines" : "Pause breaking headlines")
            }
            Button { step() } label: {
                Image(systemName: "chevron.right").frame(minWidth: 44, minHeight: 44)
            }
            .accessibilityLabel("Next breaking headline")
        }
        .font(.footnote.weight(.semibold))
        .buttonStyle(.borderless)
    }

    private func step() {
        if reduceMotion { carousel.next() } else { withAnimation(.easeInOut(duration: 0.25)) { carousel.next() } }
        if let headline = carousel.current?.headline {
            AccessibilityNotification.Announcement("Breaking: \(headline)").post()
        }
    }
}

/// Development-fixture override for Reduce Motion, so UI tests can check the reduced-motion
/// behaviour. Always off in Release builds.
enum MotionOverride {
    static var reduceMotion: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.environment["HCGNEWS_UI_TEST_REDUCE_MOTION"] == "1"
        #else
        return false
        #endif
    }
}

private extension View {
    /// Keeps `visible` in step with whether this view is on screen inside its scroll view (iOS 18+;
    /// on iOS 17 it stays true).
    @ViewBuilder
    func trackingScrollVisibility(_ visible: Binding<Bool>) -> some View {
        if #available(iOS 18.0, *) {
            onScrollVisibilityChange(threshold: 0.2) { visible.wrappedValue = $0 }
        } else {
            self
        }
    }
}
