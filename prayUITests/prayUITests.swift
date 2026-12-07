import XCTest

/// Performance of the real app on the device: launch time and smoothness (hitches) of the
/// main animations – swiping the title screen away, scrolling the home screen and swiping
/// through prayer cards.
///
/// The app is launched with "-uiTesting": it then keeps its data in a separate, emptied store
/// and does not touch scheduled reminders, so the tests never change real progress or history.
///
/// Xcode shows the measured values in the test report. After the first run you can set them
/// as a baseline (Report navigator → the test → Set Baseline); later runs that are noticeably
/// slower than the baseline then fail.
final class PrayUIPerformanceTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: Helpers

    @MainActor
    private func makeApp() -> XCUIApplication {
        let app = XCUIApplication(bundleIdentifier: "marekr.pray")
        app.launchArguments = ["-uiTesting"]
        return app
    }

    @MainActor
    private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)[identifier].firstMatch
    }

    /// Swipes the title screen away and waits for the home screen
    @MainActor
    private func openHome(_ app: XCUIApplication) {
        let title = element("title", in: app)
        XCTAssertTrue(title.waitForExistence(timeout: 10), "Title screen did not appear")
        title.swipeUp(velocity: .fast)
        XCTAssertTrue(element("home.prayers", in: app).waitForExistence(timeout: 5), "Home screen did not appear")
    }

    /// Five measured runs (plus one warm-up run that Xcode ignores)
    private var options: XCTMeasureOptions {
        let options = XCTMeasureOptions()
        options.iterationCount = 5
        return options
    }

    // MARK: Tests

    /// Time from tapping the icon to the first frame of the title screen
    @MainActor
    func testLaunchTime() throws {
        measure(metrics: [XCTApplicationLaunchMetric(waitUntilResponsive: true)], options: options) {
            let app = makeApp()
            app.launch()
            app.terminate()
        }
    }

    /// Hitches while swiping the title screen away (the cross, the glow and the background move with the finger)
    @MainActor
    func testTitleScreenSwipe() throws {
        let app = makeApp()
        let options = self.options
        options.invocationOptions = [.manuallyStart, .manuallyStop]

        measure(metrics: [XCTHitchMetric(application: app)], options: options) {
            app.launch()
            let title = element("title", in: app)
            XCTAssertTrue(title.waitForExistence(timeout: 10))
            // Like a real user: the swipe comes a moment after the title screen appears,
            // so the work of launching the app is not counted as swipe hitches
            Thread.sleep(forTimeInterval: 1.5)
            startMeasuring()
            title.swipeUp(velocity: .fast)
            _ = element("home.prayers", in: app).waitForExistence(timeout: 5)
            stopMeasuring()
            app.terminate()
        }
    }

    /// Hitches while scrolling the home screen up and down
    @MainActor
    func testHomeScreenScrolling() throws {
        let app = makeApp()
        app.launch()
        openHome(app)
        let scroll = element("home.scroll", in: app)

        measure(metrics: [XCTHitchMetric(application: app), XCTOSSignpostMetric.scrollingAndDecelerationMetric],
                options: options) {
            scroll.swipeUp(velocity: .fast)
            scroll.swipeDown(velocity: .fast)
        }
    }

    /// Hitches and memory while swiping through rosary cards (forward and back, so every run is the same)
    @MainActor
    func testPrayerCardSwipes() throws {
        let app = makeApp()
        app.launch()
        openHome(app)

        element("home.prayers", in: app).tap()
        let rosary = element("home.rosaryMysteries", in: app)
        XCTAssertTrue(rosary.waitForExistence(timeout: 5), "Prayers list did not appear")
        rosary.tap()
        let joyful = element("mysteries.joyfull", in: app)
        XCTAssertTrue(joyful.waitForExistence(timeout: 5), "Mysteries list did not appear")
        joyful.tap()

        let pages = element("session.pages", in: app)
        XCTAssertTrue(pages.waitForExistence(timeout: 5), "Prayer screen did not appear")

        measure(metrics: [XCTHitchMetric(application: app), XCTMemoryMetric(application: app)], options: options) {
            for _ in 0..<4 { pages.swipeLeft(velocity: .fast) }
            for _ in 0..<4 { pages.swipeRight(velocity: .fast) }
        }
    }
}
