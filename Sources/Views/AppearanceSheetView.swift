import SwiftUI

struct AppearanceSheetView: View {
    @EnvironmentObject var theme: ThemeManager
    @Environment(\.colorScheme) var scheme
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationStack {
            Form {
                // Предпросмотр
                Section {
                    StyledCard(padding: 14) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Предпросмотр элемента")
                                    .font(.subheadline.weight(.semibold))
                                Text("\(theme.uiStyle.label) · \(theme.palette.title) · \(Int(theme.cornerRadius)) pt")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text("Акцент")
                                .font(.caption2.weight(.semibold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(
                                    RoundedRectangle(cornerRadius: max(6, theme.cornerRadius * 0.55), style: .continuous)
                                        .fill(theme.accent(for: scheme))
                                )
                                .foregroundColor(theme.palette == .amoledMono && scheme == .dark ? .black : .white)
                        }
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
                }

                // Стиль интерфейса
                Section("Стиль интерфейса") {
                    Picker("Стиль", selection: $theme.uiStyle) {
                        ForEach(UiStyle.allCases) { st in
                            Text(st.label).tag(st)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                // Светлая / Тёмная / Системная
                Section("Тема") {
                    Picker("Режим", selection: $theme.mode) {
                        ForEach(ThemeMode.allCases) { m in
                            Text(m.label).tag(m)
                        }
                    }
                    .pickerStyle(.segmented)

                    Toggle("Глубокий чёрный (AMOLED)", isOn: $theme.amoledDark)
                }

                // Цветовая палитра
                Section("Цветовая палитра") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(AccentPalette.allCases) { pal in
                                let selected = theme.palette == pal
                                let swatchColor = pal.accentColor(isDark: scheme == .dark, customColor: theme.customColor)
                                Button {
                                    theme.palette = pal
                                } label: {
                                    VStack(spacing: 6) {
                                        ZStack {
                                            Circle()
                                                .fill(swatchColor)
                                                .frame(width: 40, height: 40)
                                            if selected {
                                                Circle()
                                                    .strokeBorder(Color.primary, lineWidth: 2.5)
                                                    .frame(width: 48, height: 48)
                                                Image(systemName: "checkmark")
                                                    .font(.caption.weight(.bold))
                                                    .foregroundColor(pal == .amoledMono && scheme == .dark ? .black : .white)
                                            }
                                        }
                                        Text(pal.title)
                                            .font(.caption2)
                                            .foregroundColor(selected ? theme.accent(for: scheme) : .secondary)
                                    }
                                    .frame(width: 68)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 6)
                    }

                    if theme.palette == .custom {
                        ColorPicker("Выберите свой цвет", selection: $theme.customColor, supportsOpacity: false)
                    }
                }

                // Закругление элементов
                Section("Закругление элементов") {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Радиус углов")
                            Spacer()
                            Text("\(Int(theme.cornerRadius)) pt")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(theme.accent(for: scheme))
                        }
                        Slider(value: $theme.cornerRadius, in: 6...30, step: 1)
                            .tint(theme.accent(for: scheme))
                    }
                }

                // Порядок вкладок внизу
                Section {
                    ForEach(Array(theme.dockOrder.enumerated()), id: \.element.id) { index, tab in
                        HStack {
                            Image(systemName: tab.systemImage)
                                .foregroundColor(theme.accent(for: scheme))
                                .frame(width: 24)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(tab.title)
                                if index == 0 {
                                    Text("Стартовый экран")
                                        .font(.caption2)
                                        .foregroundColor(theme.accent(for: scheme))
                                }
                            }
                            Spacer()
                            Button {
                                if index > 0 {
                                    theme.dockOrder.swapAt(index, index - 1)
                                }
                            } label: {
                                Image(systemName: "arrow.up")
                            }
                            .buttonStyle(.borderless)
                            .disabled(index == 0)

                            Button {
                                if index < theme.dockOrder.count - 1 {
                                    theme.dockOrder.swapAt(index, index + 1)
                                }
                            } label: {
                                Image(systemName: "arrow.down")
                            }
                            .buttonStyle(.borderless)
                            .disabled(index == theme.dockOrder.count - 1)
                        }
                    }

                    if theme.dockOrder != AppTab.defaultOrder {
                        Button("Сбросить порядок вкладок") {
                            theme.dockOrder = AppTab.defaultOrder
                        }
                    }
                } header: {
                    Text("Порядок вкладок внизу")
                }
            }
            .navigationTitle("Оформление")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") { dismiss() }
                }
            }
        }
    }
}
