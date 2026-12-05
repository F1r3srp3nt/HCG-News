import XCTest

/// UI tests. Most run against DEBUG development fixtures (HCGNEWS_UI_TEST_FIXTURES=1),
/// which show a "DEVELOPMENT FIXTURES — not live reporting" banner and use a separate
/// storage folder. One test launches the real, unconfigured app.
///
/// These are fixture tests, not live verification. Run on an iPhone and an iPad
/// simulator (see docs/BUILD-AND-TEST.md).
final class HCGNewsUITests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }

    private func launch(fixtures: Bool = true, reset: Bool = true, extra: [String: String] = [:], arguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        if fixtures {
            app.launchEnvironment["HCGNEWS_UI_TEST_FIXTURES"] = "1"
            if reset { app.launchEnvironment["HCGNEWS_UI_TEST_RESET"] = "1" }
        }
        for (k, v) in extra { app.launchEnvironment[k] = v }
        app.launchArguments += arguments
        app.launch()
        return app
    }

    private var isPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }

    private func go(to name: String, in app: XCUIApplication) {
        let tab = app.tabBars.buttons[name]
        if tab.waitForExistence(timeout: 2) { tab.tap(); return }
        let item = app.collectionViews.staticTexts[name].firstMatch
        if !item.exists, app.navigationBars.buttons["Show Sidebar"].exists { app.navigationBars.buttons["Show Sidebar"].tap() }
        XCTAssertTrue(item.waitForExistence(timeout: 5), "No navigation item named \(name)")
        item.tap()
    }

    private func openSettings(_ app: XCUIApplication) {
        if app.tabBars.firstMatch.waitForExistence(timeout: 3) {
            app.buttons["Settings"].firstMatch.tap()
        } else {
            go(to: "Settings & Account", in: app)
        }
    }

    /// Finds an element on a scrolling screen: waits for content, then swipes up until the
    /// element is on screen (lazy stacks don't create far-off cards until scrolled near).
    private func scrolledTo(_ text: String, in app: XCUIApplication, attempts: Int = 12) -> XCUIElement {
        let target = element(containing: text, in: app)
        _ = element(containing: "Fixture", in: app).waitForExistence(timeout: 10)
        var tries = 0
        while !(target.exists && target.isHittable) && tries < attempts {
            app.swipeUp()
            tries += 1
        }
        return target
    }

    private func element(containing text: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    // MARK: Real build (bundled HCG platform configuration; reads the live publication)

    func testRealBuildIsConnectedAndOffersHCGSignIn() {
        let app = launch(fixtures: false)
        XCTAssertTrue(app.otherElements.firstMatch.waitForExistence(timeout: 10))
        // The bundled configuration connects the publication: never the "not connected" state.
        XCTAssertFalse(app.staticTexts["Publication not connected"].waitForExistence(timeout: 8))
        XCTAssertFalse(element(containing: "Fixture", in: app).exists, "no sample content outside fixtures")
        openSettings(app)
        XCTAssertTrue(element(containing: "public articles never need an account", in: app).waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Open Newsroom"].exists, "no Newsroom entry without an HCG News role")
        element(containing: "public articles never need an account", in: app).tap()
        XCTAssertTrue(element(containing: "Sign in with your HCG account", in: app).waitForExistence(timeout: 5))
        XCTAssertTrue(app.secureTextFields["hcg-signin-password"].exists || app.secureTextFields["Password"].exists)
    }

    // MARK: Fixtures

    func testFixtureBannerMastheadAndNavigation() {
        let app = launch()
        XCTAssertTrue(app.staticTexts["DEVELOPMENT FIXTURES — not live reporting"].waitForExistence(timeout: 10))
        XCTAssertEqual(mastheads(in: app).count, 1, "exactly one masthead on Home")
        XCTAssertEqual(mastheads(in: app).firstMatch.label, "HCG News")
        for name in ["Sections", "Search", "Saved", "Home"] { go(to: name, in: app) }
    }

    /// A finger-like drag that stays mid-screen (from 78% to 30% of the height), unlike
    /// XCUITest's fast swipeUp(). iPhone diagnostics only: on iPad, pressing and dragging a link
    /// can start a system drag-and-drop session that leaves the app busy.
    private func dragUp(_ app: XCUIApplication) {
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.78))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.30))
        start.press(forDuration: 0.05, thenDragTo: end)
    }

    private func mastheads(in app: XCUIApplication) -> XCUIElementQuery {
        app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'masthead-'"))
    }

    /// Home puts journalism first: one masthead, a compact chip row with "Top stories" selected,
    /// a compact breaking card, the promotional panel after the stories, and content that
    /// scrolls clear of the floating tab bar.
    func testHomeLayoutPutsStoriesFirst() {
        let app = launch()
        XCTAssertTrue(element(containing: "Fixture headline", in: app).waitForExistence(timeout: 10))
        XCTAssertEqual(mastheads(in: app).count, 1)
        XCTAssertFalse(element(containing: "Future Edition", in: app).exists, "no edition label on Home")

        let top = app.descendants(matching: .any)["chip-top-stories"]
        XCTAssertTrue(top.waitForExistence(timeout: 5))
        XCTAssertTrue(top.isSelected, "Top stories is the selected category")

        let banner = app.descendants(matching: .any)["breaking-banner"]
        XCTAssertTrue(banner.exists)
        let card = app.descendants(matching: .any).matching(identifier: "article-card").firstMatch
        XCTAssertTrue(card.exists)
        XCTAssertLessThan(banner.frame.maxY, card.frame.minY, "breaking sits above the stories")
        if !isPad {
            XCTAssertLessThan(banner.frame.height, 130, "breaking card stays compact")
            // The first story starts in the top half of the screen.
            XCTAssertLessThan(card.frame.minY, app.windows.firstMatch.frame.height * 0.5)
        }

        // The promotional panel follows the stories; the end of the feed clears the tab bar.
        let panel = app.descendants(matching: .any)["home-brand-panel"]
        let breakingButton = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Breaking:'")).firstMatch
        var trace: [String] = []
        var swipes = 0
        while !panel.exists && swipes < 40 {
            app.swipeUp()
            swipes += 1
            // Which story is at the top of the screen after each drag, whether the header is back on
            // screen (a snap to the top), and which breaking headline is showing.
            let firstCard = app.descendants(matching: .any).matching(identifier: "article-card").firstMatch
            let headerBack = top.exists && top.isHittable
            trace.append("drag \(swipes): top story \(firstCard.exists ? String(firstCard.label.prefix(48)) : "-")"
                         + "\(headerBack ? " · HEADER ON SCREEN" : "") · breaking: \(breakingButton.exists ? breakingButton.label : "-")")
            if swipes % 10 == 0 {
                let shot = XCTAttachment(screenshot: app.screenshot())
                shot.name = "home-scroll-after-\(swipes)-swipes"
                shot.lifetime = .keepAlways
                add(shot)
            }
        }
        let log = XCTAttachment(string: trace.joined(separator: "\n"))
        log.name = "home-scroll-trace"
        log.lifetime = .keepAlways
        add(log)
        XCTAssertTrue(panel.exists, "promotional panel after the stories")
        for _ in 0..<3 { app.swipeUp() }
        let tabBar = app.tabBars.firstMatch
        if tabBar.exists {
            // The panel's identifier marks each of its texts; the lowest one must clear the bar.
            let panelBottom = app.descendants(matching: .any).matching(identifier: "home-brand-panel")
                .allElementsBoundByIndex.map(\.frame.maxY).max() ?? 0
            XCTAssertGreaterThan(panelBottom, 0)
            XCTAssertLessThanOrEqual(panelBottom, tabBar.frame.minY + 1, "last content clears the tab bar")
        }

        // A category chip (44-point target) opens that section.
        let politics = app.buttons.matching(NSPredicate(format: "label == %@", "Politics (fixture)")).firstMatch
        var back = 0
        while !(politics.exists && politics.isHittable) && back < 60 { app.swipeDown(); back += 1 }
        XCTAssertTrue(politics.isHittable)
        XCTAssertGreaterThanOrEqual(politics.frame.height, 43.5, "44-point target (within layout rounding)")
        politics.tap()
        XCTAssertTrue(app.navigationBars["Politics (fixture)"].waitForExistence(timeout: 5)
                      || element(containing: "Politics (fixture)", in: app).waitForExistence(timeout: 5))
    }

    /// Diagnostic, never fails: on iPhone, swipes past the end of Home with one element switched
    /// off at a time and records whether the feed snaps back to the top (attachment
    /// "home-end-of-feed-variants"). Identifies which element the snap-back depends on.
    func testHomeEndOfFeedDiagnostics() {
        guard !isPad else { return }
        enum Gesture { case swipe, drag, slowScrollViewSwipe }
        let variants: [(String, [String: String], Gesture)] = [
            ("swipeUp(), as shipped", [:], .swipe),
            ("finger-like drag, as shipped", [:], .drag),
            ("slow swipe on the scroll view, as shipped", [:], .slowScrollViewSwipe),
            ("finger-like drag, all new Home elements off", ["HCGNEWS_UI_TEST_HOME_OFF": "edge,margins,panel,refresh",
                                                             "HCGNEWS_UI_TEST_REDUCE_MOTION": "1"], .drag),
        ]
        var report: [String] = []
        for (name, env, gesture) in variants {
            let app = launch(extra: env)
            _ = element(containing: "Fixture headline", in: app).waitForExistence(timeout: 10)
            let chips = app.descendants(matching: .any)["chip-top-stories"]
            // The chip row is a lazy row: it exists only near the top. Scrolled away and then back on
            // screen without a downward drag means the feed snapped back to the top.
            var leftTop = false
            var marks: [String] = []
            var jumps = 0
            for _ in 0..<(gesture == .swipe ? 12 : 22) {
                switch gesture {
                case .swipe: app.swipeUp()
                case .drag: dragUp(app)
                case .slowScrollViewSwipe: app.scrollViews.firstMatch.swipeUp(velocity: .slow)
                }
                let headerOnScreen = chips.exists && chips.isHittable
                if !headerOnScreen { leftTop = true } else if leftTop { jumps += 1; leftTop = false }
                marks.append(headerOnScreen ? "T" : ".")
            }
            report.append("\(name): \(jumps == 0 ? "stays at the end" : "SNAPS BACK TO TOP ×\(jumps)") — header on screen per drag: \(marks.joined())")
            app.terminate()
        }
        let attachment = XCTAttachment(string: report.joined(separator: "\n"))
        attachment.name = "home-end-of-feed-variants"
        attachment.lifetime = .keepAlways
        add(attachment)
        print("HOME-END-OF-FEED\n" + report.joined(separator: "\n"))
    }

    /// With Reduce Motion the breaking card never advances by itself (and so has no pause
    /// control); the reader steps through with a 44-point Next button.
    func testBreakingRespectsReduceMotion() {
        let app = launch(extra: ["HCGNEWS_UI_TEST_REDUCE_MOTION": "1"])
        let first = element(containing: "Breaking: Fixture headline 2", in: app)
        XCTAssertTrue(first.waitForExistence(timeout: 10))
        sleep(9)  // longer than the 7-second auto-advance interval
        XCTAssertTrue(first.exists, "no automatic advance under Reduce Motion")
        XCTAssertFalse(app.buttons["Pause breaking headlines"].exists)
        let next = app.buttons["Next breaking headline"]
        XCTAssertTrue(next.exists)
        XCTAssertGreaterThanOrEqual(next.frame.height, 43.5, "44-point target (within layout rounding)")
        next.tap()
        XCTAssertTrue(element(containing: "Breaking: Fixture breaking headline two", in: app).waitForExistence(timeout: 3))
    }

    func testEditorialLabelsIncludingSponsoredAndAnnouncement() {
        let app = launch()
        XCTAssertTrue(element(containing: "Fixture headline", in: app).waitForExistence(timeout: 10))
        XCTAssertTrue(scrolledTo("Sponsored content", in: app).exists)
        XCTAssertTrue(scrolledTo("HCG Announcement", in: app).exists)
    }

    func testBreakingHeadlineNavigation() {
        let app = launch()
        let first = element(containing: "Breaking: Fixture headline 2", in: app)
        XCTAssertTrue(first.waitForExistence(timeout: 10))
        // The ticker advances by itself (like the website) and can be paused.
        let pause = app.buttons["Pause breaking headlines"]
        if pause.exists { pause.tap() }
        XCTAssertTrue(app.buttons["Resume breaking headlines"].exists || !pause.exists, "pausable unless Reduce Motion/VoiceOver")
        let next = app.buttons["Next breaking headline"]
        let current = element(containing: "Breaking: Fixture breaking headline two", in: app).exists ? 1 : 0
        next.tap()
        let expected = current == 0 ? "Breaking: Fixture breaking headline two" : "Breaking: Fixture headline 2"
        XCTAssertTrue(element(containing: expected, in: app).waitForExistence(timeout: 3))
    }

    func testEditionAndAppearanceAreIndependentChoices() {
        let app = launch()
        XCTAssertTrue(app.descendants(matching: .any)["masthead-future"].waitForExistence(timeout: 10), "Future is the default edition")
        openSettings(app)
        app.buttons["settings-edition"].firstMatch.tap()
        app.buttons["Classic"].firstMatch.tap()
        app.buttons["settings-appearance"].firstMatch.tap()
        app.buttons["Dark"].firstMatch.tap()
        if app.buttons["Done"].exists { app.buttons["Done"].tap() }
        go(to: "Home", in: app)  // on iPad, Settings replaced Home in the detail column
        XCTAssertTrue(app.descendants(matching: .any)["masthead-classic"].waitForExistence(timeout: 5), "masthead follows the edition")
    }

    func testArticleShowsDisclosureCorrectionUnsupportedNoticeAndSources() {
        let app = launch()
        let lead = scrolledTo("Fixture long headline", in: app)
        XCTAssertTrue(lead.exists)
        lead.tap()
        XCTAssertTrue(element(containing: "Fixture disclosure.", in: app).waitForExistence(timeout: 5))
        XCTAssertTrue(element(containing: "Fixture correction", in: app).exists)
        for _ in 0..<3 { app.swipeUp() }
        XCTAssertTrue(element(containing: "can't be shown in the app", in: app).waitForExistence(timeout: 5))
        XCTAssertTrue(element(containing: "Fixture source document", in: app).waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Share"].exists)
    }

    func testSummaryOnlyArticleLinksToWeb() {
        let app = launch()
        let row = scrolledTo("Fixture headline 11", in: app)
        XCTAssertTrue(row.exists)
        row.tap()
        XCTAssertTrue(element(containing: "Only a summary is available", in: app).waitForExistence(timeout: 5))
    }

    func testBookmarkPersistsAfterRelaunch() {
        var app = launch(reset: true)
        let row = scrolledTo("Fixture headline 5", in: app)
        XCTAssertTrue(row.exists)
        row.tap()
        XCTAssertTrue(app.buttons["Save"].waitForExistence(timeout: 5))
        app.buttons["Save"].tap()
        XCTAssertTrue(app.buttons["Remove from Saved"].waitForExistence(timeout: 3))
        app.terminate()
        app = launch(reset: false)
        go(to: "Saved", in: app)
        XCTAssertTrue(element(containing: "Fixture headline 5", in: app).waitForExistence(timeout: 5))
        XCTAssertTrue(element(containing: "Not downloaded", in: app).exists)
    }

    func testDownloadedArticleOpensAfterRelaunchOffline() {
        var app = launch(reset: true)
        let row = scrolledTo("Fixture headline 6", in: app)
        XCTAssertTrue(row.exists)
        row.tap()
        app.buttons["More"].firstMatch.tap()
        app.buttons["Download for Offline"].tap()
        app.terminate()

        app = launch(reset: false, extra: ["HCGNEWS_UI_TEST_OFFLINE": "1"])
        XCTAssertTrue(app.staticTexts["You're offline"].waitForExistence(timeout: 10))
        go(to: "Saved", in: app)
        let saved = element(containing: "Fixture headline 6", in: app)
        XCTAssertTrue(saved.waitForExistence(timeout: 5))
        XCTAssertTrue(element(containing: "Downloaded", in: app).exists)
        saved.tap()
        XCTAssertTrue(element(containing: "Stored copy from", in: app).waitForExistence(timeout: 5))
        XCTAssertTrue(element(containing: "Fixture paragraph with", in: app).waitForExistence(timeout: 5), "the stored body renders offline")
    }

    func testRestrictedArticleExplainsSignIn() {
        let app = launch()
        let restricted = scrolledTo("Fixture headline 7", in: app)
        XCTAssertTrue(restricted.exists)
        restricted.tap()
        XCTAssertTrue(app.staticTexts["Sign-in required"].waitForExistence(timeout: 5))
    }

    func testOfflineAndEmptyStatesAreDistinct() {
        let offline = launch(extra: ["HCGNEWS_UI_TEST_OFFLINE": "1"])
        XCTAssertTrue(offline.staticTexts["You're offline"].waitForExistence(timeout: 10))
        XCTAssertTrue(offline.buttons["Try Again"].exists)
        offline.terminate()
        let empty = launch(extra: ["HCGNEWS_UI_TEST_EMPTY": "1"])
        XCTAssertTrue(empty.staticTexts["No articles yet"].waitForExistence(timeout: 10))
        go(to: "Sections", in: empty)
        let section = element(containing: "Empty Section (fixture)", in: empty)
        XCTAssertTrue(section.waitForExistence(timeout: 5))
        section.tap()
        XCTAssertTrue(element(containing: "Nothing in Empty Section (fixture) yet", in: empty).waitForExistence(timeout: 5))
    }

    func testSearchScopeIsStated() {
        let app = launch()
        XCTAssertTrue(element(containing: "Fixture headline", in: app).waitForExistence(timeout: 10))
        go(to: "Search", in: app)
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("headline 9")
        XCTAssertTrue(element(containing: "loaded on this device during this session", in: app).waitForExistence(timeout: 5))
        XCTAssertTrue(element(containing: "Fixture headline 9", in: app).waitForExistence(timeout: 5))
    }

    func testLocalDraftSurvivesRelaunchAndIsLabelledLocal() {
        var app = launch(reset: true)
        XCTAssertTrue(element(containing: "Fixture headline", in: app).waitForExistence(timeout: 10))
        openSettings(app)
        app.buttons["Open Newsroom"].tap()
        XCTAssertTrue(element(containing: "Local drafting only", in: app).waitForExistence(timeout: 5))
        app.buttons["New Draft"].firstMatch.tap()
        // A vertical-axis TextField is exposed as a text view.
        let headline = app.descendants(matching: .any).matching(identifier: "draftHeadline").firstMatch
        XCTAssertTrue(headline.waitForExistence(timeout: 5))
        headline.tap()
        headline.typeText("UI test local draft")
        app.buttons["Save Locally"].tap()
        XCTAssertTrue(element(containing: "It is not submitted or published", in: app).exists)
        app.terminate()

        app = launch(reset: false)
        XCTAssertTrue(element(containing: "Fixture headline", in: app).waitForExistence(timeout: 10))
        openSettings(app)
        app.buttons["Open Newsroom"].tap()
        XCTAssertTrue(element(containing: "UI test local draft", in: app).waitForExistence(timeout: 5))
        XCTAssertTrue(element(containing: "Local draft", in: app).exists)
    }

    func testLargestAccessibilityTextSizeStillReadable() {
        let app = launch(arguments: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        let lead = scrolledTo("Fixture long headline", in: app)
        XCTAssertTrue(lead.exists)
        lead.tap()
        XCTAssertTrue(app.buttons["Share"].waitForExistence(timeout: 5), "article opens at the largest size")
        // At AX-XXXL the disclosure is several screens down; it must be reachable by scrolling.
        XCTAssertTrue(scrolledTo("Fixture disclosure.", in: app).exists)
    }

    func testAccountExplainsUnavailableSignInAndTechnicalSettingsAreUnderAdvanced() {
        let app = launch()
        XCTAssertTrue(element(containing: "Fixture headline", in: app).waitForExistence(timeout: 10))
        openSettings(app)
        XCTAssertTrue(element(containing: "Sign-in isn't set up", in: app).waitForExistence(timeout: 5))
        XCTAssertFalse(element(containing: "Content API", in: app).exists, "technical details live under Advanced")
        let advanced = app.buttons["settings-advanced"].firstMatch
        var swipes = 0
        while !(advanced.exists && advanced.isHittable) && swipes < 5 {
            app.swipeUp()
            swipes += 1
        }
        advanced.tap()
        XCTAssertTrue(app.navigationBars["Advanced"].waitForExistence(timeout: 5), "Advanced settings open")
        // The section may be below the fold on smaller iPhones; lists create rows as they scroll in.
        let onDevice = element(containing: "On this device", in: app)
        var down = 0
        while !onDevice.exists && down < 6 { app.swipeUp(); down += 1 }
        XCTAssertTrue(onDevice.waitForExistence(timeout: 5))
    }
}
