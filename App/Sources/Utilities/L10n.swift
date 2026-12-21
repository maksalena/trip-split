import Foundation

/// Thin wrapper over `Localizable.strings` / `.stringsdict` lookups.
enum L10n {
    static func tr(_ key: String, bundle: Bundle = .main) -> String {
        NSLocalizedString(key, bundle: bundle, comment: "")
    }

    static func tr(_ key: String, _ args: CVarArg..., bundle: Bundle = .main) -> String {
        String(format: tr(key, bundle: bundle), locale: .current, arguments: args)
    }

    /// Bundle for a specific language — used by tests to verify translations independent of device locale.
    static func bundle(for language: String) -> Bundle? {
        Bundle.main.path(forResource: language, ofType: "lproj").flatMap(Bundle.init(path:))
    }
}
