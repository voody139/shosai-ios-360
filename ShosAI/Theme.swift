import SwiftUI
import UIKit

// Typography: Inter for text, JetBrains Mono for code. Both are bundled in
// ShosAI/Fonts and registered through UIAppFonts in Info.plist.

enum ShosFont {
    static func regular(_ size: CGFloat) -> Font { .custom("Inter-Regular", size: size) }
    static func medium(_ size: CGFloat) -> Font { .custom("Inter-Medium", size: size) }
    static func semibold(_ size: CGFloat) -> Font { .custom("Inter-SemiBold", size: size) }
    static func bold(_ size: CGFloat) -> Font { .custom("Inter-Bold", size: size) }
    static func extraBold(_ size: CGFloat) -> Font { .custom("Inter-ExtraBold", size: size) }

    static func mono(_ size: CGFloat) -> Font { .custom("JetBrainsMono-Regular", size: size) }
    static func monoMedium(_ size: CGFloat) -> Font { .custom("JetBrainsMono-Medium", size: size) }
    static func monoSemibold(_ size: CGFloat) -> Font { .custom("JetBrainsMono-SemiBold", size: size) }
    static func monoBold(_ size: CGFloat) -> Font { .custom("JetBrainsMono-Bold", size: size) }
}

// Palette: black canvas, elevated greys, white as the active colour — the
// layout the reference screen uses.

enum ShosPalette {
    static let canvas = Color(red: 0.024, green: 0.024, blue: 0.027)
    static let surface = Color(red: 0.086, green: 0.086, blue: 0.094)
    static let surfaceHi = Color(red: 0.125, green: 0.125, blue: 0.137)
    static let line = Color.white.opacity(0.08)
    static let lineStrong = Color.white.opacity(0.16)
    static let text = Color(red: 0.965, green: 0.965, blue: 0.973)
    static let textDim = Color(red: 0.557, green: 0.557, blue: 0.596)
    static let textFaint = Color(red: 0.38, green: 0.38, blue: 0.42)
    static let green = Color(red: 0.36, green: 0.85, blue: 0.58)
    static let red = Color(red: 1.0, green: 0.44, blue: 0.44)
    static let yellow = Color(red: 1.0, green: 0.80, blue: 0.34)
    static let blue = Color(red: 0.42, green: 0.66, blue: 1.0)
    static let violet = Color(red: 0.63, green: 0.55, blue: 1.0)
    static let pink = Color(red: 1.0, green: 0.45, blue: 0.68)
}

enum ShosBackdrop: String, CaseIterable, Identifiable {
    case black, midnight, amber, emerald, rose

    var id: String { rawValue }

    var title: String {
        switch self {
        case .black: return "Чёрный"
        case .midnight: return "Полночь"
        case .amber: return "Янтарь"
        case .emerald: return "Изумруд"
        case .rose: return "Роза"
        }
    }

    var asset: String? {
        switch self {
        case .black: return nil
        case .midnight: return "WallMidnight"
        case .amber: return "WallAmber"
        case .emerald: return "WallEmerald"
        case .rose: return "WallRose"
        }
    }
}

struct ShosBackground: View {
    @EnvironmentObject private var store: ShosStore

    var body: some View {
        ZStack {
            ShosPalette.canvas.ignoresSafeArea()
            if let name = store.backdrop.asset, let image = UIImage(named: name) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .ignoresSafeArea()
                    .opacity(0.85)
                    .overlay(ShosPalette.canvas.opacity(0.45).ignoresSafeArea())
            }
        }
    }
}

extension View {
    @ViewBuilder
    func glassSurface(cornerRadius: CGFloat = 16) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        } else {
            self.background(
                ShosPalette.surfaceHi.opacity(0.72),
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(ShosPalette.line, lineWidth: 1)
            )
        }
    }
}

func shosColor(fromHex hex: String, fallback: Color = ShosPalette.text) -> Color {
    var s = hex.trimmingCharacters(in: .whitespacesAndNewlines)
    if s.hasPrefix("#") { s.removeFirst() }
    guard s.count == 6, let v = UInt64(s, radix: 16) else { return fallback }
    return Color(
        red: Double((v >> 16) & 0xFF) / 255.0,
        green: Double((v >> 8) & 0xFF) / 255.0,
        blue: Double(v & 0xFF) / 255.0
    )
}

func shosHex(from color: Color) -> String {
    var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
    UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
    return String(format: "#%02X%02X%02X", Int(round(r * 255)), Int(round(g * 255)), Int(round(b * 255)))
}
