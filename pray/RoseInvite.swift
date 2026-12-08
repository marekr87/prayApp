import SwiftUI

// MARK: - Inviting to a rose

/// An invitation to a rose of the Living Rosary, sent as a link. It carries the settings of the rose
/// and – from the list of members – the mystery of the invited person. The message has the App Store
/// link as well, so someone without the app can install it first.
struct RoseInvite: Hashable {
    var name: String
    var changeDay: RoseChangeDay
    var intention: String
    var includesIntroduction: Bool
    /// The mystery of the invited person in the current period, when the zelator knows it
    var mystery: RoseMystery?

    static let appStoreURL = URL(string: "https://apps.apple.com/app/id6840269650")!

    init(name: String, changeDay: RoseChangeDay, intention: String, includesIntroduction: Bool, mystery: RoseMystery? = nil) {
        self.name = name
        self.changeDay = changeDay
        self.intention = intention
        self.includesIntroduction = includesIntroduction
        self.mystery = mystery
    }

    init(rose: RoseMembership, mystery: RoseMystery? = nil) {
        self.init(name: rose.name, changeDay: rose.changeDay, intention: rose.intention,
                  includesIntroduction: rose.includesIntroduction, mystery: mystery)
    }

    /// pray://rose/join?name=…&change=…&intention=…&intro=1&mystery=…
    var url: URL {
        var components = URLComponents()
        components.scheme = DeepLink.scheme
        components.host = "rose"
        components.path = "/join"
        var items = [URLQueryItem(name: "change", value: changeDay.rawValue)]
        if !name.isEmpty { items.append(URLQueryItem(name: "name", value: name)) }
        if !intention.isEmpty { items.append(URLQueryItem(name: "intention", value: intention)) }
        if includesIntroduction { items.append(URLQueryItem(name: "intro", value: "1")) }
        if let mystery { items.append(URLQueryItem(name: "mystery", value: mystery.id)) }
        components.queryItems = items
        return components.url ?? URL(string: "\(DeepLink.scheme)://rose")!
    }

    init?(url: URL) {
        guard url.scheme == DeepLink.scheme, url.host() == "rose", url.path() == "/join",
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else { return nil }
        func value(_ name: String) -> String? { items.first { $0.name == name }?.value }
        self.init(name: value("name") ?? "",
                  changeDay: value("change").flatMap(RoseChangeDay.init(rawValue:)) ?? .firstSunday,
                  intention: value("intention") ?? "",
                  includesIntroduction: value("intro") == "1",
                  mystery: value("mystery").flatMap { id in RoseMystery.all.first { $0.id == id } })
    }
}

extension Localizer {
    /// The message with the invitation: who invites to what, the App Store link and the link to join
    func roseInviteText(_ invite: RoseInvite) -> String {
        var lines = [string("ui_rose_invite_message")]
        if !invite.name.isEmpty { lines.append("\(title("text_rose")): \(invite.name)") }
        if let mystery = invite.mystery { lines.append("\(string("ui_rose_my_mystery")): \(roseMysteryFullTitle(mystery))") }
        lines.append("")
        lines.append("1. \(string("ui_rose_invite_install")): \(RoseInvite.appStoreURL.absoluteString)")
        lines.append("2. \(string("ui_rose_invite_open")): \(invite.url.absoluteString)")
        return lines.joined(separator: "\n")
    }
}
