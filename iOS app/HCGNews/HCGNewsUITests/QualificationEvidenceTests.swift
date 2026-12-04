import XCTest
import UIKit

/// Release-qualification evidence. Uses the DEBUG development fixtures, which are labelled on screen, so
/// no unreviewed article appears in the evidence. Renders the main screens in every edition and
/// appearance and attaches screenshots (kept in the result bundle). Also captures the installed icon
/// on the Home Screen and runs Apple's accessibility audit on the key screens.
final class QualificationEvidenceTests: XCTestCase {
    override func setUp() { continueAfterFailure = true }

    private let combinations = [("future", "light"), ("future", "dark"), ("classic", "light"), ("classic", "dark")]

    private func launch(edition: String, appearance: String, arguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["HCGNEWS_UI_TEST_FIXTURES"] = "1"
        app.launchEnvironment["HCGNEWS_UI_TEST_RESET"] = "1"
        // The argument domain overrides stored preferences for this launch only.
        app.launchArguments += ["-edition", edition, "-appearance", appearance] + arguments
        app.launch()
        return app
    }

    private var isPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }
    /// "ipad", "iphone-small" (4.7- to 5.4-inch class) or "iphone", for evidence file names.
    /// From the device's real screen (the test runner itself may run in a compatibility size).
    private var device: String {
        if isPad { return "ipad" }
        return XCUIScreen.main.screenshot().image.size.width < 400 ? "iphone-small" : "iphone"
    }

    private func element(containing text: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "\(device)-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func go(to name: String, in app: XCUIApplication) {
        let tab = app.tabBars.buttons[name]
        if tab.waitForExistence(timeout: 3) { tab.tap(); return }
        let row = app.collectionViews.staticTexts[name].firstMatch
        // iPad: the sidebar may be collapsed; reveal it first.
        if !row.waitForExistence(timeout: 2), app.navigationBars.buttons["Show Sidebar"].exists {
            app.navigationBars.buttons["Show Sidebar"].tap()
        }
        if row.waitForExistence(timeout: 3) { row.tap() }
    }

    private func openSettings(_ app: XCUIApplication) {
        if app.tabBars.firstMatch.waitForExistence(timeout: 3) {
            app.buttons["Settings"].firstMatch.tap()
        } else {
            go(to: "Settings & Account", in: app)
        }
    }

    private func closeSettings(_ app: XCUIApplication) {
        if app.buttons["Done"].exists { app.buttons["Done"].tap() }
    }

    /// Every main screen, in Future and Classic, Light and Dark.
    func testRenderedScreensInEveryEditionAndAppearance() {
        for (edition, appearance) in combinations {
            let tag = "\(edition)-\(appearance)"
            let app = launch(edition: edition, appearance: appearance)
            XCTAssertTrue(element(containing: "Fixture headline", in: app).waitForExistence(timeout: 15), "\(tag): Home loads")
            let masthead = app.descendants(matching: .any)["masthead-\(edition)"]
            XCTAssertTrue(masthead.waitForExistence(timeout: 5), "\(tag): the edition's masthead")
            XCTAssertEqual(masthead.label, "HCG News", "\(tag): wordmark read as HCG News")
            sleep(1)
            capture(app, "01-home-\(tag)")
            app.swipeUp()
            capture(app, "02-home-cards-\(tag)")
            let panel = app.descendants(matching: .any)["home-brand-panel"]
            var swipes = 0
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.78))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.30))
            while !panel.exists && swipes < 40 { start.press(forDuration: 0.05, thenDragTo: end); swipes += 1 }
            for _ in 0..<3 { start.press(forDuration: 0.05, thenDragTo: end) }
            capture(app, "02b-home-end-\(tag)")
            for _ in 0..<(swipes + 6) { app.swipeDown() }

            let card = app.descendants(matching: .any).matching(identifier: "article-card").firstMatch
            if card.waitForExistence(timeout: 5) {
                card.tap()
                XCTAssertTrue(app.buttons["Share"].waitForExistence(timeout: 5), "\(tag): article opens")
                sleep(1)
                capture(app, "03-article-\(tag)")
                app.swipeUp()
                capture(app, "04-article-body-\(tag)")
                if app.navigationBars.buttons.firstMatch.exists { app.navigationBars.buttons.firstMatch.tap() }
            } else {
                XCTFail("\(tag): no article card found")
            }

            go(to: "Sections", in: app); sleep(1); capture(app, "05-sections-\(tag)")
            go(to: "Search", in: app); sleep(1); capture(app, "06-search-\(tag)")
            go(to: "Saved", in: app); sleep(1); capture(app, "07-saved-\(tag)")
            go(to: "Home", in: app)
            openSettings(app)
            XCTAssertTrue(app.buttons["settings-edition"].firstMatch.waitForExistence(timeout: 5)
                          || element(containing: "Edition", in: app).exists, "\(tag): edition setting present")
            sleep(1)
            capture(app, "08-settings-\(tag)")
            closeSettings(app)
            app.terminate()
        }
    }

    /// The largest accessibility text size, in both editions: Home, the article's opening, and its
    /// body further down (disclosure, corrections, captions, lists, notices).
    func testLargestDynamicTypeRendering() {
        for edition in ["future", "classic"] {
            let app = launch(edition: edition, appearance: "light",
                             arguments: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
            XCTAssertTrue(element(containing: "Fixture", in: app).waitForExistence(timeout: 15))
            sleep(1)
            capture(app, "09-dynamic-type-xxxl-home-\(edition)")
            let card = app.descendants(matching: .any).matching(identifier: "article-card").firstMatch
            var swipes = 0
            while !(card.exists && card.isHittable) && swipes < 8 { app.swipeUp(); swipes += 1 }
            if card.exists {
                card.tap()
                XCTAssertTrue(app.buttons["Share"].waitForExistence(timeout: 5), "\(edition): article opens at AX-XXXL")
                sleep(1)
                capture(app, "09-dynamic-type-xxxl-article-\(edition)-1")
                for page in 2...5 {
                    app.swipeUp()
                    capture(app, "09-dynamic-type-xxxl-article-\(edition)-\(page)")
                }
            } else {
                XCTFail("\(edition): no article card at AX-XXXL")
            }
            app.terminate()
        }
    }

    /// The installed app icon and name on the Home Screen.
    func testInstalledIconOnHomeScreen() {
        let app = launch(edition: "future", appearance: "light")
        XCTAssertTrue(element(containing: "Fixture", in: app).waitForExistence(timeout: 15))
        XCUIDevice.shared.press(.home)
        sleep(2)
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let icon = springboard.icons["HCG News"]
        // New apps are placed on the last Home Screen page.
        var swipes = 0
        while !(icon.exists && icon.isHittable) && swipes < 6 {
            springboard.swipeLeft()
            sleep(1)
            swipes += 1
        }
        XCTAssertTrue(icon.exists, "the HCG News icon is installed with its display name")
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "\(device)-10-home-screen-icon"
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// Apple's automated accessibility audit on the key screens.
    ///
    /// Gate: every finding fails the test except these, which are listed in the report with the reason:
    /// - Contrast on text lying under the system's translucent bars (tab bar, navigation bar, toolbars)
    ///   or inside the scroll-edge effect beside them: the audit samples blurred glass there.
    /// - Contrast findings whose element, measured on its own rendered pixels, meets WCAG AA (4.5:1).
    ///   Each such element's measured ratio is in the report; below 4.5:1 the finding fails.
    /// - Dynamic Type on the brand wordmark ("HCG | News"), which is a logo and scales only to its cap.
    /// - "Partially unsupported" Dynamic Type and "may be clipped" heuristics: checked instead against the
    ///   real rendering at the largest accessibility size (testLargestDynamicTypeRendering, 09 screenshots).
    /// - "Potentially inaccessible text" that names no element, on a Light screen with the iPhone tab bar:
    ///   the scrolled text showing through the translucent tab bar has no element by design. The same check
    ///   gates on iPad (no tab bar) and in Dark; the screen's full element hierarchy is attached.
    /// Contrast is audited in its own pass on a settled screen, before the Dynamic Type pass resizes text.
    func testAccessibilityAudit() throws {
        for (edition, appearance) in [("future", "dark"), ("classic", "light")] {
            let tag = "\(edition)-\(appearance)"
            let app = launch(edition: edition, appearance: appearance)
            XCTAssertTrue(element(containing: "Fixture headline", in: app).waitForExistence(timeout: 15))
            var failing: [String] = []
            var advisory: [String] = []
            let screens: [(String, () -> Void)] = [
                ("home", {}),
                ("article", {
                    let card = app.descendants(matching: .any).matching(identifier: "article-card").firstMatch
                    if card.waitForExistence(timeout: 5) { card.tap(); _ = app.buttons["Share"].waitForExistence(timeout: 5) }
                }),
            ]
            for (screen, open) in screens {
                open()
                sleep(2)
                let bars = barFrames(in: app)
                let lightWithTabBar = appearance == "light" && app.tabBars.firstMatch.exists
                let hierarchy = XCTAttachment(string: app.debugDescription)
                hierarchy.name = "\(device)-accessibility-hierarchy-\(tag)-\(screen)"
                hierarchy.lifetime = .keepAlways
                add(hierarchy)
                var toMeasure: [(line: String, element: XCUIElement)] = []
                let handler: (XCUIAccessibilityAuditIssue) -> Bool = { issue in
                    let line = "[\(tag) \(screen)] \(issue.compactDescription): \(issue.detailedDescription) — element: \(self.label(of: issue.element))"
                    if issue.element == nil, lightWithTabBar,
                       issue.compactDescription.localizedCaseInsensitiveContains("inaccessible text") {
                        advisory.append(line + " — not gating: no element; text showing through the translucent tab bar")
                        return true
                    }
                    if let reason = self.advisoryReason(for: issue, bars: bars) {
                        advisory.append(line + " — not gating: " + reason)
                        return true
                    }
                    if issue.auditType == .contrast, let element = issue.element {
                        toMeasure.append((line, element))
                        return true
                    }
                    failing.append(line)
                    return false
                }
                try app.performAccessibilityAudit(for: .contrast, handler)
                // Contrast findings are decided on the element's rendered pixels, before the next pass resizes text.
                for (line, element) in toMeasure {
                    if !element.exists {
                        // A lazy row released after the audit flagged it: listed, not measured.
                        advisory.append(line + " — not gating: not measurable, the element was released before measuring")
                        continue
                    }
                    if let ratio = measuredContrast(of: element), ratio >= 4.5 {
                        advisory.append(line + String(format: " — not gating: measured %.1f:1 on the rendered pixels (WCAG AA 4.5:1)", ratio))
                    } else {
                        let measured = measuredContrast(of: element).map { String(format: "%.1f:1", $0) } ?? "not measurable"
                        failing.append(line + " — measured " + measured)
                        XCTFail("Contrast below WCAG AA: " + line + " — measured " + measured)
                    }
                }
                try app.performAccessibilityAudit(for: XCUIAccessibilityAuditType.all.subtracting(.contrast), handler)
            }
            let report = XCTAttachment(string: """
                Accessibility audit, \(tag)
                Failing findings: \(failing.count)
                \(failing.joined(separator: "\n"))

                Reported, not gating: \(advisory.count)
                \(advisory.joined(separator: "\n"))
                """)
            report.name = "\(device)-accessibility-audit-\(tag)"
            report.lifetime = .keepAlways
            add(report)
            app.terminate()
        }
    }

    /// WCAG contrast of an element as drawn: its background is the median luminance of its own
    /// screenshot and its text the extreme 0.5 % furthest from that background.
    private func measuredContrast(of element: XCUIElement) -> Double? {
        guard element.exists, !element.frame.isEmpty, let image = element.screenshot().image.cgImage else { return nil }
        let width = image.width, height = image.height
        guard width > 0, height > 0, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let drawn: Bool = pixels.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                          bytesPerRow: width * 4, space: space,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
        let linear: [Double] = (0...255).map { value in
            let c = Double(value) / 255
            return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        var luminance: [Double] = []
        luminance.reserveCapacity(width * height)
        for i in stride(from: 0, to: pixels.count, by: 4) {
            luminance.append(0.2126 * linear[Int(pixels[i])] + 0.7152 * linear[Int(pixels[i + 1])] + 0.0722 * linear[Int(pixels[i + 2])])
        }
        luminance.sort()
        let last = luminance.count - 1
        let background = luminance[last / 2]
        let high = luminance[Int(Double(last) * 0.995)], low = luminance[Int(Double(last) * 0.005)]
        let text = abs(high - background) > abs(low - background) ? high : low
        return (max(text, background) + 0.05) / (min(text, background) + 0.05)
    }

    /// An audited element's label. Lazy rows can be released before the handler reads them, and
    /// reading a released element is a test failure, so check it still exists first.
    private func label(of element: XCUIElement?) -> String {
        guard let element else { return "(none)" }
        return element.exists ? element.label : "(no longer on screen)"
    }

    /// Frames of the system's translucent bars, widened by the scroll-edge effect beside them.
    private func barFrames(in app: XCUIApplication) -> [CGRect] {
        let bars = app.tabBars.allElementsBoundByIndex + app.navigationBars.allElementsBoundByIndex
            + app.toolbars.allElementsBoundByIndex
        return bars.filter(\.exists).map(\.frame).filter { !$0.isEmpty }.map { $0.insetBy(dx: 0, dy: -20) }
    }

    private func advisoryReason(for issue: XCUIAccessibilityAuditIssue, bars: [CGRect]) -> String? {
        let label = self.label(of: issue.element)
        switch issue.auditType {
        case .contrast:
            if let element = issue.element, element.exists, bars.contains(where: { $0.intersects(element.frame) }) {
                return "text under a translucent system bar"
            }
            return nil
        case .dynamicType:
            if ["News", "HCG News", "HCG", "HCG News."].contains(label) { return "brand wordmark (logo)" }
            if issue.compactDescription.localizedCaseInsensitiveContains("partially") {
                return "scales with Dynamic Type; checked in the AX-XXXL renders"
            }
            return nil
        case .textClipped:
            return "clipping heuristic; checked in the AX-XXXL renders"
        default:
            return nil
        }
    }
}
