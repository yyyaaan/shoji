import Foundation
import NaturalLanguage
import Translation

/// The most of the clipboard one press takes; past it, the start.
let translateLimit = 5000
let english = Locale.Language(identifier: "en")

/// One ⌃⌥T: the clipboard text, Apple's translation, and Google's once asked for. Never saved or logged.
struct ClipTranslation {
    let id = UUID()
    var source = ""
    var clipped = false
    var language: String?
    var text: String?
    /// Why there is no text, or that it's on the way while both are nil.
    var note: String?
    var google: String?
    var googleNote: String?
    var askingGoogle = false
}

/// On this Mac only: the language from the text itself, then the pair's downloaded model.
func translateOnDevice(_ text: String) async -> (language: String?, text: String?, note: String?) {
    let recognizer = NLLanguageRecognizer()
    recognizer.processString(text)
    guard let tag = recognizer.dominantLanguage, tag != .undetermined else { return (nil, nil, "Couldn't tell the language") }
    let source = Locale.Language(identifier: tag.rawValue)
    let name = Locale.current.localizedString(forIdentifier: tag.rawValue) ?? tag.rawValue
    if source.languageCode == .english { return (name, nil, "Already in English") }
    switch await LanguageAvailability().status(from: source, to: english) {
    case .installed:
        do { return (name, try await TranslationSession(installedSource: source, target: english).translate(text).targetText, nil) }
        catch { return (name, nil, error.localizedDescription) }
    case .supported:
        return (name, nil, "\(name) isn't downloaded: System Settings › General › Language & Region › Translation Languages")
    default:
        return (name, nil, "\(name) can't be translated on this Mac")
    }
}

/// Only from a click, as the text leaves the Mac. The keyless endpoint Google's own widgets use: unofficial, so a
/// failure offers translate.google.com instead.
func translateWithGoogle(_ text: String) async -> (text: String?, error: String?) {
    var request = URLRequest(url: URL(string: "https://translate.googleapis.com/translate_a/single?client=gtx&sl=auto&tl=en&dt=t")!)
    request.httpMethod = "POST"
    request.timeoutInterval = 15
    request.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
    request.httpBody = Data(("q=" + formEncoded(text)).utf8)
    do {
        let (data, response) = try await URLSession.shared.data(for: request)
        if let code = (response as? HTTPURLResponse)?.statusCode, code != 200 { return (nil, "Google returned HTTP \(code)") }
        // [[[translated, original, …], …], …]: one entry per sentence.
        guard let json = try JSONSerialization.jsonObject(with: data) as? [Any], let parts = json.first as? [Any] else {
            return (nil, "Unreadable Google response")
        }
        let text = parts.compactMap { ($0 as? [Any])?.first as? String }.joined()
        return text.isEmpty ? (nil, "Google sent no translation") : (text, nil)
    } catch {
        return (nil, error.localizedDescription)
    }
}

func googleTranslateURL(_ text: String) -> URL? {
    URL(string: "https://translate.google.com/?sl=auto&tl=en&op=translate&text=" + formEncoded(String(text.prefix(2000))))
}

/// Strict, so `+`, `&` and non-ASCII letters are escaped too.
private func formEncoded(_ text: String) -> String {
    text.addingPercentEncoding(withAllowedCharacters: CharacterSet(charactersIn:
        "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")) ?? ""
}
