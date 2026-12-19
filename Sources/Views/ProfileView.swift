import SwiftUI

struct ProfileView: View {
    @EnvironmentObject var vm: AppViewModel
    @EnvironmentObject var theme: ThemeManager
    @Environment(\.colorScheme) var scheme

    @State private var showNicknameAlert: Bool = false
    @State private var draftNickname: String = ""

    var body: some View {
        StyledBackdrop {
            let detail = vm.profileVm?.educationDetails.first
            let teachers = AnalyticsCalculator.extractTeachers(days: vm.scheduleVm?.weekdays ?? [])
            let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"

            ScrollView {
                LazyVStack(spacing: 14) {
                    // 1. Шапка профиля
                    StyledCard(padding: 18) {
                        HStack(spacing: 16) {
                            AvatarCircleView(image: vm.userpicImage, name: vm.displayName, size: 74)

                            VStack(alignment: .leading, spacing: 5) {
                                HStack(spacing: 6) {
                                    Text(vm.displayName)
                                        .font(.headline)
                                        .lineLimit(2)
                                    Button {
                                        draftNickname = vm.nickname
                                        showNicknameAlert = true
                                    } label: {
                                        Image(systemName: "pencil")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.secondary)
                                    }
                                }

                                if let group = vm.groupName {
                                    Text(group)
                                        .font(.caption2.weight(.semibold))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 3)
                                        .background(Capsule().fill(theme.accent(for: scheme).opacity(0.18)))
                                        .foregroundColor(theme.accent(for: scheme))
                                }

                                if let detail {
                                    Text("\(detail.specialty.trimmingCharacters(in: .whitespacesAndNewlines)) · \(detail.specialtyName.trimmingCharacters(in: .whitespacesAndNewlines))")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer(minLength: 0)
                        }
                    }

                    // 2. Обучение
                    if let detail {
                        StyledCard(padding: 18) {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("Обучение")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(theme.accent(for: scheme))

                                if !vm.nickname.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                    infoRow("ФИО", vm.fullLegalName)
                                }
                                infoRow("Уровень", detail.educationLevel.trimmingCharacters(in: .whitespacesAndNewlines))
                                infoRow("Форма обучения", detail.studyForm.trimmingCharacters(in: .whitespacesAndNewlines))
                                infoRow("Курс", "\(detail.course)")
                                infoRow("Год поступления", "\(detail.entranceYear)")
                                infoRow("Срок обучения", "\(Int(detail.studyPeriod)) года")
                                if let inst = detail.institute?.trimmingCharacters(in: .whitespacesAndNewlines), !inst.isEmpty {
                                    infoRow("Институт", inst)
                                }
                                if let dep = detail.department?.trimmingCharacters(in: .whitespacesAndNewlines), !dep.isEmpty {
                                    infoRow("Кафедра", dep)
                                }
                            }
                        }
                    }

                    // 3. Преподаватели
                    if !teachers.isEmpty {
                        StyledCard(padding: 18) {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("Преподаватели (\(teachers.count))")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(theme.accent(for: scheme))

                                ForEach(Array(teachers.enumerated()), id: \.element.id) { idx, teacher in
                                    if idx > 0 { Divider() }
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(teacher.name)
                                            .font(.subheadline.weight(.medium))
                                        Text(teacher.subjects.joined(separator: ", "))
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }

                    // 4. Сессия и выход
                    StyledCard(padding: 18) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Сессия")
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(theme.accent(for: scheme))

                            infoRow(
                                "Кука действует до",
                                vm.sessionExpiryDate.map { DateFormatUtils.formatDateTime($0) } ?? "неизвестно"
                            )
                            if vm.lastUpdatedMillis > 0 {
                                let d = Date(timeIntervalSince1970: Double(vm.lastUpdatedMillis) / 1000.0)
                                infoRow("Обновлено", DateFormatUtils.formatDateTime(d))
                            }

                            Button {
                                Task { await vm.refreshCoreData() }
                            } label: {
                                Label("Обновить все данные", systemImage: "arrow.clockwise")
                                    .font(.subheadline.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 44)
                                    .background(Capsule().fill(theme.accent(for: scheme).opacity(0.16)))
                                    .foregroundColor(theme.accent(for: scheme))
                            }
                            .padding(.top, 4)

                            Button(role: .destructive) {
                                vm.logout()
                            } label: {
                                Label("Выйти из аккаунта", systemImage: "rectangle.portrait.and.arrow.right")
                                    .font(.subheadline.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 44)
                                    .overlay(Capsule().strokeBorder(theme.dangerColor(for: scheme).opacity(0.5), lineWidth: 1))
                                    .foregroundColor(theme.dangerColor(for: scheme))
                            }
                        }
                    }

                    // 5. Подпись версии и автора
                    VStack(spacing: 2) {
                        Text("eCUMpus v\(version)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text("by mobwx")
                            .font(.caption2)
                            .foregroundStyle(.secondary.opacity(0.8))
                    }
                    .padding(.vertical, 8)
                }
                .padding(16)
            }
            .refreshable {
                await vm.refreshCoreData()
            }
        }
        .alert("Никнейм в приложении", isPresented: $showNicknameAlert) {
            TextField("Например, mobwx", text: $draftNickname)
            Button("Сохранить") {
                vm.nickname = String(draftNickname.trimmingCharacters(in: .whitespacesAndNewlines).prefix(28))
                vm.showToast(vm.nickname.isEmpty ? "Возвращено имя из eCampus" : "Ник обновлён")
            }
            if !vm.nickname.isEmpty {
                Button("Сбросить", role: .destructive) {
                    vm.nickname = ""
                    vm.showToast("Возвращено имя из eCampus")
                }
            }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text("Отображается вместо ФИО на главной и в профиле. Оставьте пустым, чтобы вернуть имя с портала.")
        }
    }

    private func infoRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer(minLength: 10)
            Text(value)
                .font(.caption.weight(.medium))
                .multilineTextAlignment(.trailing)
        }
    }
}
