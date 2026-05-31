import Foundation

struct InputSource: Identifiable, Equatable {
    let id: String
    let localizedName: String
    let isEnabled: Bool
    let category: Category

    enum Category: String {
        case keyboard = "TISCategoryKeyboardInputSource"
        case palette = "TISCategoryPaletteInputSource"
        case ink = "TISCategoryInkInputSource"
        case unknown
    }
}
