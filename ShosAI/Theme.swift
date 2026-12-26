import SwiftUI
import UIKit

// 3.6.0 appearance: theme_mode (system/light/dark), accent_color, Liquid Glass
// cards, and the dark-first palette the Android build ships with.

enum ShosPalette {
    static let canvas = Color(red: 0.043, green: 0.047, blue: 0.059)
    static let surface = Color(red: 0.086, green: 0.094, blue: 0.114)
    static let surfaceHi = Color(red: 0.118, green: 0.129, blue: 0.153)
    static let line = Color.white.opacity(0.09)
    static let text = Color(red: 0.95, green: 0.96, blue: 0.98)
    static let textDim = Color(red: 0.55, green: 0.58, blue: 0.64)
    static let accent = Color(red: 0.36, green: 0.63, blue: 1.0)
    static let green = Color(red: 0.30, green: 0.85, blue: 0.52)
    static let red = Color(red: 1.0, green: 0.42, blue: 0.42)
    static let yellow = Color(red: 1.0, green: 0.78, blue: 0.30)
}

struct ShosBackground: View {
    @EnvironmentObject private var store: ShosStore

    var body: some View {
        ZStack {
            ShosPalette.canvas.ignoresSafeArea()
            RadialGradient(
                colors: [store.accentColor.opacity(0.16), .clear],
                center: .topLeading, startRadius: 10, endRadius: 460
            )
            .ignoresSafeArea()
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

func shosColor(fromHex hex: String, fallback: Color = ShosPalette.accent) -> Color {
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
