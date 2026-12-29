import Foundation

/// How the dog shows what it holds: the dog's own setting, which Shoji reads to know where ⌘L belongs.
enum DogForm: String, CaseIterable {
    /// The panel under the menu bar dog.
    case dropdown
    /// Noren, on a display with a notch; the others keep the dropdown.
    case island

    static let key = "form"
    /// Shoji's ⌘L to the dog, and the dog's answer when its island took it.
    static let ask = Notification.Name("dev.dogbar.askHachi")
    static let askTaken = Notification.Name("fi.yan.shoji.askTaken")

    init(saved: String?) {
        self = saved.flatMap(DogForm.init(rawValue:)) ?? .island
    }
}
