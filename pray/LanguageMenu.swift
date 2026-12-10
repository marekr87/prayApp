import SwiftUI

// MARK: - Language of the app, on every screen

/// The globe: one choice changes the language of the app and of all prayers (separate languages are
/// in Settings). On Home it shows the language name; on the other screens only the globe, next to
/// the other buttons – never in place of the back button.
struct LanguageMenu: View {
    @Environment(Localizer.self) private var loc
    var showsName = true

    var body: some View {
        Menu {
            // The system language first, in its own section titled "System" (like the system theme)
            Section(loc.string("ui_appearance_system")) {
                languageButton(Localizer.defaultLanguage)
            }
            Section {
                ForEach(AppLanguage.ordered.dropFirst()) { language in
                    languageButton(language)
                }
            }
        } label: {
            if showsName {
                // In a toolbar a label shows only its icon unless asked otherwise
                // "Język: Polski" – clear also inside the prayer's "…" menu
                Label("\(loc.title("text_language")): \(loc.language.nativeName)", systemImage: "globe")
                    .labelStyle(.titleAndIcon)
            } else {
                Image(systemName: "globe")
            }
        }
        .accessibilityLabel(loc.title("text_language"))
    }

    private func languageButton(_ language: AppLanguage) -> some View {
        Button {
            loc.selectAll(language)
        } label: {
            if language == loc.language && loc.usesSingleLanguage {
                Label(language.nativeName, systemImage: "checkmark")
            } else {
                Text(language.nativeName)
            }
        }
    }
}

extension View {
    /// The globe among the buttons on the right of the navigation bar
    /// Without the globe no toolbar item is added at all (an empty one still left a tiny button)
    @ViewBuilder
    func languageMenuInToolbar(_ shown: Bool = true) -> some View {
        if shown {
            toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    LanguageMenu(showsName: false)
                }
            }
        } else {
            self
        }
    }
}
