import Foundation

/// Thin wrapper over `Localizable.strings` / `.stringsdict` lookups.
enum L10n {
    static func tr(_ key: String, bundle: Bundle = .main) -> String {
        NSLocalizedString(key, bundle: bundle, comment: "")
    }

    static func tr(_ key: String, _ args: CVarArg..., bundle: Bundle = .main) -> String {
        // Plural rules must follow the language of the strings, not the device region:
        // Russian text formatted with an English locale picks `other` for 5 ("5 участника").
        String(format: tr(key, bundle: bundle), locale: locale(of: bundle), arguments: args)
    }

    /// Locale matching the language the bundle's strings are actually loaded in.
    static func locale(of bundle: Bundle) -> Locale {
        let url = bundle.bundleURL
        if url.pathExtension == "lproj" {
            return Locale(identifier: url.deletingPathExtension().lastPathComponent)
        }
        return Locale(identifier: bundle.preferredLocalizations.first ?? Locale.current.identifier)
    }

    /// Bundle for a specific language — used by tests to verify translations independent of device locale.
    static func bundle(for language: String) -> Bundle? {
        Bundle.main.path(forResource: language, ofType: "lproj").flatMap(Bundle.init(path:))
    }
}
