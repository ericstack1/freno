import Foundation

/// The app speaks Spanish or English. The switch is in the settings.
@MainActor enum Language {
    static var english = false
    static var locale: Locale { Locale(identifier: english ? "en_US" : "es_MX") }
}

/// Both texts side by side, so none is ever missing.
@MainActor func t(_ spanish: String, _ english: String) -> String { Language.english ? english : spanish }
