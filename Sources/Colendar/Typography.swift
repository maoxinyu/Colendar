import SwiftUI

extension Font {
    // Use the named faces because several MiSans weights share the same system weight.
    enum MiSansFace: String {
        case light = "Light"
        case regular = "Regular"
        case medium = "Medium"
        case semibold = "Semibold"
        case bold = "Bold"
        case heavy = "Heavy"
    }

    static func miSans(_ size: CGFloat = 13, _ face: MiSansFace = .regular) -> Font {
        .custom("MiSans-" + face.rawValue, fixedSize: size)
    }
}
