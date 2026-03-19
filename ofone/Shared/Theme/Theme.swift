import SwiftUI

// MARK: - Color Palette
extension Color {
    static let mtBackground    = Color(hex: "0A0A0F")   // почти чёрный
    static let mtSurface       = Color(hex: "12121A")   // карточки
    static let mtSurface2      = Color(hex: "1C1C28")   // вложенные элементы
    static let mtAccent        = Color(hex: "6C63FF")   // фиолетовый акцент
    static let mtAccentSoft    = Color(hex: "6C63FF").opacity(0.15)
    static let mtGreen         = Color(hex: "00D9A3")   // статус онлайн / успех
    static let mtTextPrimary   = Color(hex: "F0EEFF")
    static let mtTextSecondary = Color(hex: "7B7A9D")
    static let mtBubbleMe      = Color(hex: "6C63FF")   // мои сообщения
    static let mtBubbleThem    = Color(hex: "1E1E2E")   // чужие сообщения
    static let mtBorder        = Color(hex: "2A2A3E")

    init(hex: String) {
        let h = hex.trimmingCharacters(in: .alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: h).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255
        let g = Double((int >> 8)  & 0xFF) / 255
        let b = Double(int         & 0xFF) / 255
        self.init(red: r, green: g, blue: b)
    }
}

// MARK: - Typography
extension Font {
    static let mtTitle     = Font.system(size: 20, weight: .semibold, design: .rounded)
    static let mtHeadline  = Font.system(size: 16, weight: .semibold, design: .rounded)
    static let mtBody      = Font.system(size: 15, weight: .regular,  design: .default)
    static let mtCaption   = Font.system(size: 12, weight: .regular,  design: .monospaced)
    static let mtSmall     = Font.system(size: 11, weight: .medium,   design: .rounded)
}

// MARK: - Spacing
struct MT {
    static let xs:  CGFloat = 4
    static let sm:  CGFloat = 8
    static let md:  CGFloat = 16
    static let lg:  CGFloat = 24
    static let xl:  CGFloat = 32
    static let cornerSm: CGFloat = 10
    static let cornerMd: CGFloat = 16
    static let cornerLg: CGFloat = 22
}

// MARK: - Shared ViewModifiers
struct MTCardStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(Color.mtSurface)
            .cornerRadius(MT.cornerMd)
            .overlay(
                RoundedRectangle(cornerRadius: MT.cornerMd)
                    .strokeBorder(Color.mtBorder, lineWidth: 0.5)
            )
    }
}

extension View {
    func mtCard() -> some View { modifier(MTCardStyle()) }
}
