import Foundation
import SwiftUI
import Testing
@testable import pray

@MainActor
struct AccessibilityTests {
    @Test func accessibilityTextsExistInEveryLanguage() {
        let keys = ["ui_accessibility", "ui_prayer_text_size", "ui_reading_mode", "ui_bold_prayers", "ui_tap_to_advance",
                    "ui_speech_rate", "ui_auto_read", "ui_simple_home", "ui_accessibility_hint",
                    "guide_accessibility_t", "guide_accessibility_b"]
        for key in keys {
            for language in AppLanguage.allCases {
                #expect(Extras.has(key, code: language.code), "\(key) [\(language.code)]")
            }
        }
    }

    /// Restoring the factory settings also turns the accessibility settings back off
    @Test func factoryResetClearsAccessibilitySettings() {
        let defaults = UserDefaults(suiteName: "AccessibilityTests")!
        defaults.removePersistentDomain(forName: "AccessibilityTests")
        defaults.set(1.8, forKey: AccessibilityKeys.textScale)
        defaults.set(true, forKey: AccessibilityKeys.readingMode)
        defaults.set(true, forKey: AccessibilityKeys.simpleHome)
        FactorySettings.clearSettings(in: defaults)
        for key in AccessibilityKeys.all { #expect(defaults.object(forKey: key) == nil, "\(key)") }
    }

    @Test func boldMakesEveryWeightHeavier() {
        #expect(PrayerFont.bolder(.regular) == .semibold)
        #expect(PrayerFont.bolder(.semibold) == .bold)
        #expect(PrayerFont.bolder(.bold) == .heavy)
    }

    @Test func rangesAreSensible() {
        #expect(AccessibilityKeys.textScaleRange.contains(1))
        #expect(AccessibilityKeys.speechRateRange.contains(1))
        #expect(5.0.clamped(to: AccessibilityKeys.speechRateRange) == AccessibilityKeys.speechRateRange.upperBound)
    }

    /// The watch gets the size and weight of the prayer text from the phone
    @Test func watchGetsTheTextSettings() {
        UserDefaults.standard.set(1.4, forKey: AccessibilityKeys.textScale)
        UserDefaults.standard.set(true, forKey: AccessibilityKeys.boldText)
        defer {
            UserDefaults.standard.removeObject(forKey: AccessibilityKeys.textScale)
            UserDefaults.standard.removeObject(forKey: AccessibilityKeys.boldText)
        }
        let snapshot = WatchSnapshot.make(loc: Localizer(), app: AppState())
        #expect(snapshot.textScale == 1.4)
        #expect(snapshot.boldText == true)
    }
}
