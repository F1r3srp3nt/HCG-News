import SwiftUI
import NewsCore
import NewsAppModel

struct HomeView: View {
    @Environment(NewsAppEnvironment.self) private var env
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        let home = env.home
        Group {
            if sizeClass == .regular || HomeDiagnostics.structure.hasPrefix("nested") { WideHomeFeed() } else { CompactHomeFeed() }
        }
        .screenBackground()
        .navigationTitle("Home")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .principal) { CompactMasthead() }
        }
        .task {
            await home.loadIfNeeded()
            await env.sections.loadIfNeeded()
        }
    }
}

/// Home on iPad and other wide layouts: the header, then a lazy stack of the feed with an
/// adaptive card grid. This is the structure qualified on iPad (it passed every iPad test);
/// the single-stack iPhone structure below made the iPad's main thread stall while scrolling.
struct WideHomeFeed: View {
    @Environment(NewsAppEnvironment.self) private var env
    @Environment(Router.self) private var router
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        let home = env.home
        ScrollViewReader { proxy in
            ScrollView {
                // The one masthead is the wordmark in the navigation bar. Above the stories only a
                // quiet dateline, the sections and (when the publication flags one) breaking news.
                VStack(alignment: .leading, spacing: 0) {
                    HomeDateline()
                        .padding(.horizontal, gutter)
                        .padding(.top, 4)
                    SectionChips()
                        .padding(.top, 8)
                    if home.breaking.current != nil {
                        BreakingNewsBanner(carousel: Bindable(home).breaking) { article in
                            home.scrollAnchor = article.id
                            router.open(.article(article.id))
                        }
                        .padding(.horizontal, gutter)
                        .padding(.top, 4)
                    }
                    content(home: home)
                        .padding(.horizontal, gutter)
                        .padding(.bottom, 24)
                        .frame(maxWidth: 1040)
                        .frame(maxWidth: .infinity)
                }
            }
            // Room for the last story and the footer to scroll clear of the floating tab bar.
            .contentMargins(.bottom, HomeDiagnostics.off("margins") ? 0 : 24, for: .scrollContent)
            .tabBarLegibleOverContent(!HomeDiagnostics.off("edge"))
            .refreshable(enabled: !HomeDiagnostics.off("refresh")) { await home.reload() }
            .onAppear {
                // Restore the reader's place when returning from an article or after a layout change.
                if let anchor = home.scrollAnchor { proxy.scrollTo(anchor, anchor: .center) }
            }
        }
    }

    private var gutter: CGFloat { sizeClass == .regular ? 32 : 16 }

    @ViewBuilder
    private func content(home: HomeModel) -> some View {
        switch home.state {
        case .idle, .loading:
            LoadingStateView(label: "Loading HCG News")
        case .failed(let error):
            PublicationErrorView(error: error, problems: env.contentConfigurationProblems) { await home.reload() }
        case .loaded(let content):
            loaded(content, home: home)
        }
    }

    @ViewBuilder
    private func loaded(_ content: HomeContent, home: HomeModel) -> some View {
        @Bindable var home = home
        let wide = sizeClass == .regular
        LazyVStack(alignment: .leading, spacing: 0) {
            if let error = home.refreshError {
                InlineErrorRow(error: error) { await home.reload() }.padding(.top, 12)
            }
            if content.isEmpty {
                MessageStateView(title: "No articles yet",
                                 message: env.platformAccount != nil
                                    ? "The publication returned no published articles. If articles are live on news.hakmicapitalgroup.com, the publication hasn't opened public reading to apps yet; Settings › Advanced › Check Connection shows the details."
                                    : "The publication has no published articles to show right now.",
                                 systemImage: "newspaper", retry: { await home.reload() })
            }

            if let lead = content.lead {
                FeedHeader(title: content.hasEditorialFeatured ? "Featured" : "Top story")
                link(lead, home: home) {
                    LeadArticleCard(summary: lead, wide: wide, download: env.saved.download(for: lead.id))
                        .padding(.vertical, 12)
                }
                // Further editorially featured stories (only when the publication marked them).
                let moreFeatured = Array(content.featured.dropFirst())
                if !moreFeatured.isEmpty {
                    cardGrid(moreFeatured, home: home, wide: wide)
                }
            }

            let latest = content.hasEditorialFeatured ? content.latest : Array(content.latest.dropFirst())
            if !latest.isEmpty {
                FeedHeader(title: "Latest", trailing: home.lastUpdated.map { "Updated \(NewsDate.short($0))" })
                cardGrid(latest, home: home, wide: wide) { item in
                    if item.id == latest.last?.id { Task { await home.loadMore() } }
                }
                if home.isLoadingMore {
                    ProgressView().frame(maxWidth: .infinity).padding()
                } else if content.nextCursor == nil, latest.count > 6 {
                    Text("You're up to date.")
                        .font(.footnote)
                        .foregroundStyle(Palette.secondaryText)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 20)
                }
            }
            if !content.isEmpty, !HomeDiagnostics.off("panel") {
                BrandPanel()
                    .padding(.top, 28)
                    .accessibilityIdentifier("home-brand-panel")
            }
        }
        .frame(maxWidth: wide ? 1040 : 760, alignment: .leading)
    }

    private func link<Label: View>(_ item: ArticleSummary, home: HomeModel, @ViewBuilder label: () -> Label) -> some View {
        NavigationLink(value: Route.article(item.id)) { label() }
            .buttonStyle(.plain)
            .id(item.id)
            .simultaneousGesture(TapGesture().onEnded { home.scrollAnchor = item.id })
    }

    /// Stream cards: one column on iPhone, an adaptive grid on wider screens (as on the website).
    @ViewBuilder
    private func cardGrid(_ items: [ArticleSummary], home: HomeModel, wide: Bool,
                          onAppear: @escaping (ArticleSummary) -> Void = { _ in }) -> some View {
        if !wide && HomeDiagnostics.structure == "nested-nogrid" {
            // Diagnostics only: the cards as direct rows of the feed's lazy stack.
            ForEach(items) { item in
                link(item, home: home) { StreamCard(summary: item, download: env.saved.download(for: item.id)) }
                    .padding(.top, item.id == items.first?.id ? 12 : 20)
                    .onAppear { onAppear(item) }
            }
        } else {
        LazyVGrid(columns: wide ? [GridItem(.adaptive(minimum: 300), spacing: 20, alignment: .top)] : [GridItem(.flexible())],
                  alignment: .leading, spacing: 20) {
            ForEach(items) { item in
                link(item, home: home) { StreamCard(summary: item, download: env.saved.download(for: item.id)) }
                    .onAppear { onAppear(item) }
            }
        }
        .padding(.top, 12)
        }
    }
}

/// Home on iPhone: one lazy stack, the scroll view's only child, with every row as a direct
/// child. Lazy stacks and grids nested in a plain stack lost the scroll position on iPhone
/// (reaching the end of Home returned the reader to the top).
struct CompactHomeFeed: View {
    @Environment(NewsAppEnvironment.self) private var env
    @Environment(Router.self) private var router
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        let home = env.home
        ScrollViewReader { proxy in
            ScrollView {
                if wide {
                    // iPad and other wide layouts: the header, then a lazy stack of the feed with an
                    // adaptive card grid (the structure qualified on iPad).
                    VStack(alignment: .leading, spacing: 0) {
                        header(home: home)
                        LazyVStack(alignment: .leading, spacing: 0) {
                            content(home: home)
                        }
                        .padding(.horizontal, gutter)
                        .frame(maxWidth: 1104, alignment: .leading)
                        .frame(maxWidth: .infinity)
                        Color.clear.frame(height: 24).accessibilityHidden(true)
                    }
                } else {
                    // iPhone: one lazy stack, the scroll view's only child, with every row (header,
                    // section heads, each card, footer) as a direct child. Lazy stacks and grids nested
                    // in a plain stack lost the scroll position on iPhone: reaching the end of Home
                    // returned the reader to the top.
                    LazyVStack(alignment: .leading, spacing: 0) {
                        header(home: home)
                        content(home: home)
                        Color.clear.frame(height: 24).accessibilityHidden(true)
                    }
                }
            }
            // Room for the last story and the footer to scroll clear of the floating tab bar.
            .contentMargins(.bottom, HomeDiagnostics.off("margins") ? 0 : 24, for: .scrollContent)
            .tabBarLegibleOverContent(!HomeDiagnostics.off("edge"))
            .refreshable(enabled: !HomeDiagnostics.off("refresh")) { await home.reload() }
            .onAppear {
                // Restore the reader's place when returning from an article or after a layout change.
                if let anchor = home.scrollAnchor { proxy.scrollTo(anchor, anchor: .center) }
            }
        }
    }

    private var gutter: CGFloat { sizeClass == .regular ? 32 : 16 }
    private var wide: Bool { sizeClass == .regular }

    /// The one masthead is the wordmark in the navigation bar. Above the stories only a quiet
    /// dateline, the sections and (when the publication flags one) breaking news.
    @ViewBuilder
    private func header(home: HomeModel) -> some View {
        HomeDateline()
            .padding(.horizontal, gutter)
            .padding(.top, 4)
        SectionChips()
            .padding(.top, 8)
        if home.breaking.current != nil {
            BreakingNewsBanner(carousel: Bindable(home).breaking) { article in
                home.scrollAnchor = article.id
                router.open(.article(article.id))
            }
            .padding(.horizontal, gutter)
            .padding(.top, 4)
        }
    }

    /// A feed row inside the gutters. On wide layouts the enclosing stack provides the gutters
    /// and the centred column.
    @ViewBuilder
    private func column<V: View>(_ row: V) -> some View {
        if wide {
            row
        } else {
            row
                .padding(.horizontal, gutter)
                .frame(maxWidth: 792, alignment: .leading)
                .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder
    private func content(home: HomeModel) -> some View {
        switch home.state {
        case .idle, .loading:
            column(LoadingStateView(label: "Loading HCG News"))
        case .failed(let error):
            column(PublicationErrorView(error: error, problems: env.contentConfigurationProblems) { await home.reload() })
        case .loaded(let content):
            loaded(content, home: home)
        }
    }

    /// The feed's rows, each a direct child of Home's lazy stack.
    @ViewBuilder
    private func loaded(_ content: HomeContent, home: HomeModel) -> some View {
        if let error = home.refreshError {
            column(InlineErrorRow(error: error) { await home.reload() }.padding(.top, 12))
        }
        if content.isEmpty {
            column(MessageStateView(title: "No articles yet",
                                    message: env.platformAccount != nil
                                        ? "The publication returned no published articles. If articles are live on news.hakmicapitalgroup.com, the publication hasn't opened public reading to apps yet; Settings › Advanced › Check Connection shows the details."
                                        : "The publication has no published articles to show right now.",
                                    systemImage: "newspaper", retry: { await home.reload() }))
        }

        if let lead = content.lead {
            column(FeedHeader(title: content.hasEditorialFeatured ? "Featured" : "Top story"))
            column(link(lead, home: home) {
                LeadArticleCard(summary: lead, wide: wide, download: env.saved.download(for: lead.id))
                    .padding(.vertical, 12)
            })
            // Further editorially featured stories (only when the publication marked them).
            let moreFeatured = Array(content.featured.dropFirst())
            if !moreFeatured.isEmpty {
                cards(moreFeatured, home: home)
            }
        }

        let latest = content.hasEditorialFeatured ? content.latest : Array(content.latest.dropFirst())
        if !latest.isEmpty {
            column(FeedHeader(title: "Latest", trailing: home.lastUpdated.map { "Updated \(NewsDate.short($0))" }))
            cards(latest, home: home) { item in
                if item.id == latest.last?.id { Task { await home.loadMore() } }
            }
            if home.isLoadingMore {
                column(ProgressView().frame(maxWidth: .infinity).padding())
            } else if content.nextCursor == nil, latest.count > 6 {
                column(Text("You're up to date.")
                    .font(.footnote)
                    .foregroundStyle(Palette.secondaryText)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20))
            }
        }
        if !content.isEmpty, !HomeDiagnostics.off("panel") {
            column(BrandPanel()
                .padding(.top, 28)
                .accessibilityIdentifier("home-brand-panel"))
        }
    }

    private func link<Label: View>(_ item: ArticleSummary, home: HomeModel, @ViewBuilder label: () -> Label) -> some View {
        NavigationLink(value: Route.article(item.id)) { label() }
            .buttonStyle(.plain)
            .id(item.id)
            .simultaneousGesture(TapGesture().onEnded { home.scrollAnchor = item.id })
    }

    /// Stream cards. iPhone: one card per row of Home's lazy stack. Wide layouts: an adaptive
    /// grid (as on the website).
    @ViewBuilder
    private func cards(_ items: [ArticleSummary], home: HomeModel,
                       onAppear: @escaping (ArticleSummary) -> Void = { _ in }) -> some View {
        if wide {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 20, alignment: .top)],
                      alignment: .leading, spacing: 20) {
                ForEach(items) { item in
                    link(item, home: home) { StreamCard(summary: item, download: env.saved.download(for: item.id)) }
                        .onAppear { onAppear(item) }
                }
            }
            .padding(.top, 12)
        } else {
            ForEach(items) { item in
                column(link(item, home: home) { StreamCard(summary: item, download: env.saved.download(for: item.id)) }
                    .padding(.top, item.id == items.first?.id ? 12 : 20))
                    .onAppear { onAppear(item) }
            }
        }
    }
}

/// Categories: a compact, horizontally scrolling row of chips. "Top stories" (this feed) is
/// selected; each section opens its own feed. The row runs to the screen edge with a fade, so
/// it reads as scrollable.
struct SectionChips: View {
    @Environment(NewsAppEnvironment.self) private var env
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        let gutter: CGFloat = sizeClass == .regular ? 32 : 16
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                CategoryChip(title: "Top stories", selected: true)
                    .accessibilityIdentifier("chip-top-stories")
                if case .loaded(let nodes) = env.sections.state {
                    ForEach(nodes) { node in
                        NavigationLink(value: Route.section(slug: node.section.slug, name: node.section.name)) {
                            CategoryChip(title: node.section.name, selected: false)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .scrollTargetLayout()
        }
        .scrollIndicators(.hidden)
        .contentMargins(.horizontal, gutter, for: .scrollContent)
        // Not the feed's bottom margin, which would otherwise apply to this nested row too.
        .contentMargins(.vertical, 0, for: .scrollContent)
        .mask {
            HStack(spacing: 0) {
                Color.black
                LinearGradient(colors: [.black, .black.opacity(0)], startPoint: .leading, endPoint: .trailing)
                    .frame(width: 28)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Sections")
        .accessibilityIdentifier("home-section-chips")
    }
}

/// One category chip: filled when selected, outlined otherwise; 44-point touch height.
struct CategoryChip: View {
    let title: String
    let selected: Bool

    var body: some View {
        Text(title)
            .font(Typography.sans(.subheadline, weight: selected ? .semibold : .medium))
            .foregroundStyle(selected ? Palette.onAccent : Palette.primaryText)
            .lineLimit(1)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(Capsule().fill(selected ? Palette.accent : Color.clear))
            .overlay(Capsule().strokeBorder(selected ? Color.clear : Palette.silver.opacity(0.45), lineWidth: 1))
            .frame(minHeight: 44)
            .contentShape(Rectangle())
            .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
}

extension View {
    /// Keeps tab bar labels and icons legible over scrolling content: on iOS 26 the content
    /// behind the floating tab bar is fully obscured (hard scroll-edge effect) instead of blurred.
    @ViewBuilder
    func tabBarLegibleOverContent(_ enabled: Bool = true) -> some View {
        if enabled, #available(iOS 26.0, *) {
            scrollEdgeEffectStyle(.hard, for: .bottom)
        } else {
            self
        }
    }
}

extension View {
    /// Pull to refresh, unless switched off (development diagnostics only).
    @ViewBuilder
    func refreshable(enabled: Bool, action: @escaping @Sendable () async -> Void) -> some View {
        if enabled { refreshable(action: action) } else { self }
    }
}

/// Development-fixture switches that turn off one Home element at a time, so UI tests can find
/// which one a layout behaviour depends on. Always empty in Release builds.
enum HomeDiagnostics {
    /// Which Home container to use on iPhone: "" (shipped), "nested" or "nested-nogrid".
    static var structure: String {
        #if DEBUG
        return ProcessInfo.processInfo.environment["HCGNEWS_UI_TEST_HOME_STRUCTURE"] ?? ""
        #else
        return ""
        #endif
    }

    static func off(_ part: String) -> Bool {
        #if DEBUG
        let value = ProcessInfo.processInfo.environment["HCGNEWS_UI_TEST_HOME_OFF"] ?? ""
        return value.split(separator: ",").contains(Substring(part))
        #else
        return false
        #endif
    }
}
