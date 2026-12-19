import SwiftUI
import UIKit

enum AppTab: String, CaseIterable, Identifiable, Codable {
    case home
    case schedule
    case study
    case stats
    case profile

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "Главная"
        case .schedule: return "Пары"
        case .study: return "Учёба"
        case .stats: return "Стат."
        case .profile: return "Профиль"
        }
    }

    var systemImage: String {
        switch self {
        case .home: return "house.fill"
        case .schedule: return "calendar"
        case .study: return "book.fill"
        case .stats: return "chart.bar.fill"
        case .profile: return "person.fill"
        }
    }

    static let defaultOrder: [AppTab] = [.home, .schedule, .study, .stats, .profile]
}

enum ThemeMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return "Система"
        case .light: return "Светлая"
        case .dark: return "Тёмная"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

enum UiStyle: String, CaseIterable, Identifiable {
    case standard
    case frostedGlass

    var id: String { rawValue }

    var label: String {
        switch self {
        case .standard: return "Стандартный"
        case .frostedGlass: return "Матовое стекло"
        }
    }

    var subtitle: String {
        switch self {
        case .standard: return "Чистый iOS"
        case .frostedGlass: return "Frosted Glass"
        }
    }
}

enum AccentPalette: String, CaseIterable, Identifiable {
    case standard
    case amoledMono
    case custom
    case sage
    case lavender
    case ocean
    case emerald
    case coral
    case rose

    var id: String { rawValue }

    var title: String {
        switch self {
        case .standard: return "По умолчанию"
        case .amoledMono: return "AMOLED Моно"
        case .custom: return "Свой цвет"
        case .sage: return "Шалфей"
        case .lavender: return "Лаванда"
        case .ocean: return "Океан"
        case .emerald: return "Изумруд"
        case .coral: return "Терракота"
        case .rose: return "Роза"
        }
    }

    func accentColor(isDark: Bool, customColor: Color) -> Color {
        switch self {
        case .standard: return isDark ? Color(hex: 0xA8C7FA) : Color(hex: 0x1A73E8)
        case .amoledMono: return isDark ? .white : Color(hex: 0x111113)
        case .custom: return customColor
        case .sage: return isDark ? Color(hex: 0xA6E088) : Color(hex: 0x32621B)
        case .lavender: return isDark ? Color(hex: 0xD6C4FF) : Color(hex: 0x60499C)
        case .ocean: return isDark ? Color(hex: 0x88DFDE) : Color(hex: 0x006363)
        case .emerald: return isDark ? Color(hex: 0x7FE3C5) : Color(hex: 0x0B6E55)
        case .coral: return isDark ? Color(hex: 0xFFBCB2) : Color(hex: 0x943C30)
        case .rose: return isDark ? Color(hex: 0xFFB2CD) : Color(hex: 0xA6295D)
        }
    }

    func secondaryOrbColor(isDark: Bool, customColor: Color) -> Color {
        switch self {
        case .standard: return isDark ? Color(hex: 0x8E6CE6) : Color(hex: 0x7C4DFF)
        case .amoledMono: return Color(hex: 0x52525B)
        case .custom: return customColor.opacity(0.7)
        case .sage: return Color(hex: 0x386666)
        case .lavender: return Color(hex: 0xC2598C)
        case .ocean: return Color(hex: 0x4B82C4)
        case .emerald: return Color(hex: 0x3C82A8)
        case .coral: return Color(hex: 0xD48A45)
        case .rose: return Color(hex: 0xB85D43)
        }
    }
}

@MainActor
final class ThemeManager: ObservableObject {
    private let defaults = UserDefaults.standard

    @Published var mode: ThemeMode { didSet { defaults.set(mode.rawValue, forKey: "theme_mode") } }
    @Published var uiStyle: UiStyle { didSet { defaults.set(uiStyle.rawValue, forKey: "ui_style") } }
    @Published var palette: AccentPalette { didSet { defaults.set(palette.rawValue, forKey: "accent_palette") } }
    @Published var customColor: Color { didSet { saveCustomColor(customColor) } }
    @Published var cornerRadius: Double { didSet { defaults.set(cornerRadius, forKey: "corner_radius") } }
    @Published var amoledDark: Bool { didSet { defaults.set(amoledDark, forKey: "amoled_dark") } }
    @Published var dockOrder: [AppTab] {
        didSet { defaults.set(dockOrder.map { $0.rawValue }.joined(separator: ","), forKey: "dock_order_v1") }
    }

    init() {
        let modeRaw = defaults.string(forKey: "theme_mode") ?? ThemeMode.system.rawValue
        self.mode = ThemeMode(rawValue: modeRaw) ?? .system

        let styleRaw = defaults.string(forKey: "ui_style") ?? UiStyle.frostedGlass.rawValue
        self.uiStyle = UiStyle(rawValue: styleRaw) ?? .frostedGlass

        let paletteRaw = defaults.string(forKey: "accent_palette") ?? AccentPalette.standard.rawValue
        self.palette = AccentPalette(rawValue: paletteRaw) ?? .standard

        let r = defaults.object(forKey: "custom_r") as? Double ?? 0.26
        let g = defaults.object(forKey: "custom_g") as? Double ?? 0.52
        let b = defaults.object(forKey: "custom_b") as? Double ?? 0.96
        self.customColor = Color(red: r, green: g, blue: b)

        let savedRadius = defaults.object(forKey: "corner_radius") as? Double ?? 20.0
        self.cornerRadius = min(max(savedRadius, 6.0), 30.0)
        self.amoledDark = defaults.bool(forKey: "amoled_dark")

        if let rawOrder = defaults.string(forKey: "dock_order_v1") {
            let parsed = rawOrder.split(separator: ",").compactMap { AppTab(rawValue: String($0)) }
            var unique: [AppTab] = []
            for tab in parsed where !unique.contains(tab) { unique.append(tab) }
            for tab in AppTab.defaultOrder where !unique.contains(tab) { unique.append(tab) }
            self.dockOrder = unique
        } else {
            self.dockOrder = AppTab.defaultOrder
        }
    }

    private func saveCustomColor(_ color: Color) {
        let ui = UIColor(color)
        var r: CGFloat = 0.26
        var g: CGFloat = 0.52
        var b: CGFloat = 0.96
        var a: CGFloat = 1.0
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        defaults.set(Double(r), forKey: "custom_r")
        defaults.set(Double(g), forKey: "custom_g")
        defaults.set(Double(b), forKey: "custom_b")
    }

    func accent(for scheme: ColorScheme) -> Color {
        palette.accentColor(isDark: scheme == .dark, customColor: customColor)
    }

    func isPureAmoled(for scheme: ColorScheme) -> Bool {
        scheme == .dark && (palette == .amoledMono || amoledDark)
    }

    func backgroundColor(for scheme: ColorScheme) -> Color {
        if isPureAmoled(for: scheme) { return .black }
        return scheme == .dark ? Color(hex: 0x0F1116) : Color(hex: 0xF5F7FB)
    }

    func cardFillColor(for scheme: ColorScheme) -> Color {
        if isPureAmoled(for: scheme) { return Color(hex: 0x0A0A0D) }
        return scheme == .dark ? Color(hex: 0x1A1D24) : .white
    }

    func successColor(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x7CE29B) : Color(hex: 0x137333)
    }

    func warningColor(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0xFFD166) : Color(hex: 0xC26401)
    }

    func infoColor(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x8AB4F8) : Color(hex: 0x1558B0)
    }

    func dangerColor(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0xFF8A80) : Color(hex: 0xD93025)
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

/// Фоновый слой приложения: нативный градиент со световыми сферами для Матового стекла
/// или чистый фон / AMOLED #000000 для Стандартного стиля.
struct StyledBackdrop<Content: View>: View {
    @EnvironmentObject var theme: ThemeManager
    @Environment(\.colorScheme) var scheme
    let content: () -> Content

    init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    var body: some View {
        ZStack {
            if theme.uiStyle == .frostedGlass {
                let isDark = scheme == .dark
                let primary = theme.accent(for: scheme)
                let secondary = theme.palette.secondaryOrbColor(isDark: isDark, customColor: theme.customColor)

                ZStack {
                    LinearGradient(
                        colors: isDark
                            ? (theme.isPureAmoled(for: scheme)
                                ? [.black, Color(hex: 0x07080D), .black]
                                : [Color(hex: 0x070B14), Color(hex: 0x0E1629), Color(hex: 0x070B14)])
                            : [Color(hex: 0xE8F1FC), Color(hex: 0xF2ECFA), Color(hex: 0xE5F4FC)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    Circle()
                        .fill(primary.opacity(isDark ? 0.34 : 0.24))
                        .frame(width: 320, height: 320)
                        .blur(radius: 75)
                        .offset(x: -110, y: -220)
                    Circle()
                        .fill(secondary.opacity(isDark ? 0.28 : 0.20))
                        .frame(width: 280, height: 280)
                        .blur(radius: 75)
                        .offset(x: 130, y: 20)
                    Circle()
                        .fill(Color(hex: 0x38BDF8).opacity(isDark ? 0.22 : 0.18))
                        .frame(width: 260, height: 260)
                        .blur(radius: 70)
                        .offset(x: -70, y: 280)
                }
                .ignoresSafeArea()
            } else {
                theme.backgroundColor(for: scheme)
                    .ignoresSafeArea()
            }

            content()
        }
    }
}

/// Универсальная карточка: в режиме Матового стекла использует настоящий системный .ultraThinMaterial / .regularMaterial iOS.
struct StyledCard<Content: View>: View {
    @EnvironmentObject var theme: ThemeManager
    @Environment(\.colorScheme) var scheme
    let padding: CGFloat
    let content: () -> Content

    init(padding: CGFloat = 16, @ViewBuilder content: @escaping () -> Content) {
        self.padding = padding
        self.content = content
    }

    var body: some View {
        let radius = CGFloat(theme.cornerRadius)
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)

        Group {
            if theme.uiStyle == .frostedGlass {
                content()
                    .padding(padding)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        shape
                            .fill(scheme == .dark ? AnyShapeStyle(.ultraThinMaterial) : AnyShapeStyle(.regularMaterial))
                            .overlay(
                                shape.fill(
                                    scheme == .dark
                                        ? Color.white.opacity(0.05)
                                        : Color.white.opacity(0.35)
                                )
                            )
                    )
                    .overlay(
                        shape.strokeBorder(
                            LinearGradient(
                                colors: scheme == .dark
                                    ? [Color.white.opacity(0.28), Color.white.opacity(0.07), Color.white.opacity(0.16)]
                                    : [Color.white.opacity(0.95), Color.white.opacity(0.35)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 0.9
                        )
                    )
                    .clipShape(shape)
            } else {
                content()
                    .padding(padding)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(shape.fill(theme.cardFillColor(for: scheme)))
                    .overlay(
                        shape.strokeBorder(
                            theme.isPureAmoled(for: scheme)
                                ? Color.white.opacity(0.14)
                                : Color.primary.opacity(scheme == .dark ? 0.06 : 0.05),
                            lineWidth: 0.8
                        )
                    )
                    .clipShape(shape)
            }
        }
    }
}
