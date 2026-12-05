import SwiftUI

// The HCG News brand.
// - Future Edition: the official HCG NEWS wordmark (Resources › HCGNewsWordmark), the transparent
//   artwork with its metallic lettering and cyan glow. It is shown at its own proportions and is
//   never recoloured, stretched, blended or placed on a plate.
// - Classic Edition: the classic metallic HCG logo, a hairline and "News" in italic Newsreader.
// On Home there is exactly one masthead: the wordmark in the navigation bar.

/// The edition's HCG logo on its own (Classic wordmark, attribution).
struct HCGMark: View {
    var height: CGFloat = 28
    @Environment(\.edition) private var edition

    var body: some View {
        Image(edition.logoAsset)
            .resizable()
            .interpolation(.high)
            .aspectRatio(edition.logoAspectRatio, contentMode: .fit)
            .frame(height: height)
            .accessibilityLabel("HCG")
    }
}

/// The publication wordmark for the current edition. VoiceOver reads "HCG News".
struct NewsWordmark: View {
    /// Height of the Classic HCG mark; the Future wordmark is drawn at 1.5× this (it includes its glow).
    var logoHeight: CGFloat = 28
    /// Grows with Dynamic Type up to 1.6×. Off where the space is fixed, such as the navigation bar.
    var scalesWithText = true
    @Environment(\.edition) private var edition
    @ScaledMetric(relativeTo: .title) private var scale: CGFloat = 1

    /// Width ÷ height of the official artwork as bundled (trimmed to its glow).
    static let officialAspectRatio: CGFloat = 1571.0 / 360.0

    var body: some View {
        let h = scalesWithText ? min(logoHeight * scale, logoHeight * 1.6) : logoHeight
        Group {
            if edition == .future {
                Image("HCGNewsWordmark")
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(Self.officialAspectRatio, contentMode: .fit)
                    .frame(maxWidth: h * 1.5 * Self.officialAspectRatio, maxHeight: h * 1.5)
            } else {
                HStack(alignment: .center, spacing: h * 0.33) {
                    HCGMark(height: h)
                    Rectangle()
                        .fill(Palette.separator)
                        .frame(width: 1, height: h * 0.9)
                    Text("News")
                        // In fixed spaces (the navigation bar) the word still follows the reader's text
                        // size, up to Extra Large so it can't outgrow the bar; elsewhere it follows the
                        // logo, which itself scales with text size.
                        .font(Self.wordmarkFont(size: h * 0.82, relativeTo: scalesWithText ? nil : .body))
                        .dynamicTypeSize(...(scalesWithText ? DynamicTypeSize.accessibility5 : .xLarge))
                        .foregroundStyle(Palette.primaryText)
                        .fixedSize()
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("HCG News")
        .accessibilityAddTraits(.isImage)
    }

    /// Italic Newsreader at the logo's scale (the system italic serif if it can't load).
    static func wordmarkFont(size: CGFloat, relativeTo style: Font.TextStyle? = nil) -> Font {
        let name = BrandFonts.newsreader(.regular, italic: true)
        if let style {
            return BrandFonts.available(name) ? .custom(name, size: size, relativeTo: style) : .system(style, design: .serif).italic()
        }
        return BrandFonts.available(name) ? .custom(name, fixedSize: size) : .system(size: size, design: .serif).italic()
    }
}

/// The one masthead on Home: the wordmark in the navigation bar, beside the account button.
struct CompactMasthead: View {
    @Environment(\.edition) private var edition

    var body: some View {
        NewsWordmark(logoHeight: 21, scalesWithText: false)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("masthead-\(edition.rawValue)")
    }
}

/// The quiet line above the feed: today's date and the publisher.
struct HomeDateline: View {
    var body: some View {
        Text("\(NewsDate.day(Date())) · A Hakmi Capital Group publication")
            .font(Typography.sans(.caption))
            .foregroundStyle(Palette.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The publication's promise, from the website's hero. On Home it sits after the stories,
/// not above them. Classic: the "HCG News." wordmark. Future: the command-centre backdrop.
struct BrandPanel: View {
    @Environment(\.edition) private var edition
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        let content = VStack(alignment: .leading, spacing: 8) {
            Text("HAKMI CAPITAL GROUP")
                .font(Typography.kicker)
                .foregroundStyle(Palette.accent)
            if edition == .classic {
                (Text("HCG News") + Text(".").foregroundColor(Palette.accent))
                    .font(Typography.headline(.title2, weight: .medium))
                    .foregroundStyle(Palette.primaryText)
            }
            Text("The future of information.")
                .font(Typography.serifItalic(.title3))
                .foregroundStyle(edition == .future && colorScheme == .dark ? Color.white.opacity(0.94) : Palette.silver)
            Text("Technology, business, markets and the ideas shaping tomorrow.")
                .font(Typography.sans(.footnote))
                .foregroundStyle(edition == .future && colorScheme == .dark ? Color.white.opacity(0.86) : Palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)

        if edition == .future {
            content
                .padding(.vertical, sizeClass == .regular ? 28 : 20)
                .padding(.horizontal, 16)
                .background { FutureBackdrop() }
                .clipShape(RoundedRectangle(cornerRadius: edition.cornerRadius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: edition.cornerRadius, style: .continuous)
                    .strokeBorder(Palette.separator, lineWidth: 1))
        } else {
            content
                .padding(.vertical, 12)
                .overlay(alignment: .top) {
                    Rectangle().fill(Palette.primaryText).frame(height: 2).accessibilityHidden(true)
                }
        }
    }
}

/// The Future Edition's command-centre backdrop (from the website), shaded so text stays
/// legible. In Light appearance, a quiet signal-tinted surface instead.
struct FutureBackdrop: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if colorScheme == .dark {
            Image("FutureCommandCenter")
                .resizable()
                .aspectRatio(contentMode: .fill)
                // An even scrim first, so the text keeps at least 4.5:1 over the brightest
                // part of the artwork; then the website's left-to-right and bottom shading.
                .overlay(Color.black.opacity(0.5))
                .overlay(
                    LinearGradient(colors: [Color.black.opacity(0.92), Color.black.opacity(0.62), Color.black.opacity(0.25)],
                                   startPoint: .leading, endPoint: .trailing))
                .overlay(LinearGradient(colors: [Color.black.opacity(0.7), .clear], startPoint: .bottom, endPoint: .center))
                .accessibilityHidden(true)
        } else {
            ZStack {
                Palette.surface
                RadialGradient(colors: [Palette.accent.opacity(0.16), .clear], center: UnitPoint(x: 0.75, y: 0.25),
                               startRadius: 0, endRadius: 320)
            }
            .accessibilityHidden(true)
        }
    }
}

/// "A Hakmi Capital Group publication", with the classic HCG mark.
struct PublisherAttribution: View {
    var large = false

    var body: some View {
        VStack(spacing: 10) {
            Image("HCGClassicLogo")
                .resizable()
                .interpolation(.high)
                .aspectRatio(EditionChoice.classic.logoAspectRatio, contentMode: .fit)
                .frame(height: large ? 56 : 32)
                .accessibilityHidden(true)
            Text("A Hakmi Capital Group publication")
                .font(Typography.sans(.footnote))
                .foregroundStyle(Palette.secondaryText)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("A Hakmi Capital Group publication")
    }
}
