import Foundation
import Testing
@testable import pray

@MainActor
struct RoseInviteTests {
    @Test func linkRoundTrips() throws {
        let mystery = RoseMystery.all[7]
        let invite = RoseInvite(name: "Róża św. Józefa & co", changeDay: .firstSaturday,
                                intention: "Za rodziny – o pokój", includesIntroduction: true, mystery: mystery)
        let parsed = try #require(RoseInvite(url: invite.url))
        #expect(parsed == invite)
        #expect(DeepLink.routes(for: invite.url) == [.roseInvite(invite)])
    }

    @Test func withoutMysteryTheInvitedPersonChooses() throws {
        let invite = RoseInvite(name: "", changeDay: .firstSunday, intention: "", includesIntroduction: false)
        let parsed = try #require(RoseInvite(url: invite.url))
        #expect(parsed.mystery == nil && parsed.name.isEmpty)
        // Other rose links still open the rose
        #expect(DeepLink.routes(for: URL(string: "pray://rose")!) == [.rose])
    }

    @Test func messageHasBothLinks() {
        let loc = Localizer()
        let invite = RoseInvite(name: "A", changeDay: .firstDay, intention: "", includesIntroduction: false)
        let text = loc.roseInviteText(invite)
        #expect(text.contains(RoseInvite.appStoreURL.absoluteString))
        #expect(text.contains(invite.url.absoluteString))
        for key in ["ui_rose_invite", "ui_rose_invite_message", "ui_rose_invite_install", "ui_rose_invite_open"] {
            for language in AppLanguage.allCases {
                #expect(Extras.has(key, code: language.code), "\(key) [\(language.code)]")
            }
        }
    }
}

@MainActor
struct SharedIntentionTests {
    @Test func linkCarriesTheIntention() {
        let text = "Za zdrowie babci & dziadka – 100%"
        let url = SharedIntention.url(text)
        #expect(SharedIntention.text(from: url) == text)
        #expect(DeepLink.routes(for: url) == [.sharedIntention(text)])
        #expect(DeepLink.routes(for: URL(string: "pray://intention/add?text=%20")!) == [.intentions])
    }

    @Test func messageHasTheLinks() {
        let message = Localizer().intentionShareText("A")
        #expect(message.contains(SharedIntention.url("A").absoluteString))
        #expect(message.contains(RoseInvite.appStoreURL.absoluteString))
        for key in ["ui_intention_share", "ui_intention_share_message", "ui_intention_share_add"] {
            for language in AppLanguage.allCases {
                #expect(Extras.has(key, code: language.code), "\(key) [\(language.code)]")
            }
        }
    }
}
