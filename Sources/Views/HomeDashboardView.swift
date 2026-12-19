import SwiftUI

struct HomeDashboardView: View {
    @EnvironmentObject var vm: AppViewModel
    @EnvironmentObject var theme: ThemeManager
    @Environment(\.colorScheme) var scheme

    let onOpenCustomize: () -> Void
    let onGoToSchedule: () -> Void
    let onGoToStats: () -> Void
    let onGoToExams: () -> Void
    let onGoToProfile: () -> Void

    var body: some View {
        StyledBackdrop {
            TimelineView(.periodic(from: Date(), by: 60)) { context in
                let now = context.date
                let cfg = vm.homeConfig
                let anyVisible = cfg.showProfileCard || cfg.showAttendance || cfg.showAverageGrade || cfg.showTodaySchedule || cfg.showNextExam

                if !anyVisible {
                    VStack(spacing: 12) {
                        Text("Все блоки на главной скрыты")
                            .font(.headline)
                        Text("Включите нужные виджеты, чтобы видеть важное при открытии")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                        Button(action: onOpenCustomize) {
                            Label("Настроить главную", systemImage: "slider.horizontal.3")
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 18)
                                .padding(.vertical, 10)
                                .background(Capsule().fill(theme.accent(for: scheme).opacity(0.18)))
                        }
                        .tint(theme.accent(for: scheme))
                    }
                    .padding(28)
                } else {
                    let courses = vm.currentCourses
                    let stats = courses.isEmpty ? nil : AnalyticsCalculator.computeOverall(courses: courses, lessonsByTypeId: vm.lessonsByTypeId)
                    let todayLessons = vm.scheduleVm?.weekdays.first(where: { DateFormatUtils.isSameDay($0.date, as: now) })?.lessons ?? []
                    let activeOrNext = todayLessons.first { lesson in
                        guard let end = DateFormatUtils.parseDateTime(lesson.timeEnd) else { return false }
                        return now < end
                    }
                    let nextExam: ExamItem? = {
                        let exams = AnalyticsCalculator.extractExams(courses: courses, lessonsByTypeId: vm.lessonsByTypeId)
                        let todayStart = Calendar.current.startOfDay(for: now)
                        return exams.first(where: { ex in
                            let ungraded = ex.grade == 0 && (ex.gradeText?.isEmpty ?? true)
                            let d = DateFormatUtils.parseDateOnly(ex.date)
                            return ungraded && (d == nil || d! >= todayStart)
                        }) ?? exams.first
                    }()

                    ScrollView {
                        VStack(spacing: 12) {
                            if vm.isRefreshing || vm.isSyncingStats {
                                ProgressView(value: vm.isSyncingStats && vm.syncProgress > 0 ? vm.syncProgress : nil)
                                    .tint(theme.accent(for: scheme))
                            }

                            if cfg.showProfileCard {
                                Button(action: onGoToProfile) {
                                    StyledCard(padding: 16) {
                                        HStack(spacing: 14) {
                                            AvatarCircleView(image: vm.userpicImage, name: vm.displayName, size: 54)
                                            VStack(alignment: .leading, spacing: 3) {
                                                Text(greetingText(for: now))
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                                Text(vm.displayName)
                                                    .font(.headline)
                                                    .foregroundColor(.primary)
                                                    .lineLimit(1)
                                                if let group = vm.groupName {
                                                    Text(group)
                                                        .font(.caption.weight(.semibold))
                                                        .foregroundColor(theme.accent(for: scheme))
                                                }
                                            }
                                            Spacer()
                                            Image(systemName: "chevron.right")
                                                .font(.caption.weight(.semibold))
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                }
                                .buttonStyle(.plain)
                            }

                            if cfg.showAttendance || cfg.showAverageGrade {
                                HStack(spacing: 12) {
                                    if cfg.showAttendance {
                                        let missed = stats?.unexcusedMissed ?? 0
                                        let pct = stats?.attendancePercent ?? 100
                                        let hasData = (stats?.totalMarked ?? 0) > 0
                                        Button(action: onGoToStats) {
                                            StyledCard(padding: 15) {
                                                VStack(alignment: .leading, spacing: 4) {
                                                    Text("Пропуски (н)")
                                                        .font(.caption)
                                                        .foregroundStyle(.secondary)
                                                    Text(hasData ? "\(missed)" : "—")
                                                        .font(.system(size: 28, weight: .semibold))
                                                        .foregroundColor(missed > 0 ? theme.dangerColor(for: scheme) : theme.successColor(for: scheme))
                                                    Text(hasData ? "посещ. \(pct)%" : "загрузка...")
                                                        .font(.caption2)
                                                        .foregroundStyle(.secondary)
                                                }
                                            }
                                        }
                                        .buttonStyle(.plain)
                                    }

                                    if cfg.showAverageGrade {
                                        Button(action: onGoToStats) {
                                            StyledCard(padding: 15) {
                                                VStack(alignment: .leading, spacing: 4) {
                                                    Text("Средний балл")
                                                        .font(.caption)
                                                        .foregroundStyle(.secondary)
                                                    Text(stats?.averageGrade.map { String(format: "%.2f", $0) } ?? "—")
                                                        .font(.system(size: 28, weight: .semibold))
                                                        .foregroundColor(theme.accent(for: scheme))
                                                    Text((stats?.gradedCount ?? 0) > 0 ? "оценок: \(stats!.gradedCount)" : "пока нет оценок")
                                                        .font(.caption2)
                                                        .foregroundStyle(.secondary)
                                                }
                                            }
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }

                            if cfg.showTodaySchedule {
                                StyledCard(padding: 16) {
                                    VStack(alignment: .leading, spacing: 10) {
                                        HStack {
                                            Text("Пары сегодня")
                                                .font(.subheadline.weight(.semibold))
                                            Spacer()
                                            Button("Все пары →", action: onGoToSchedule)
                                                .font(.caption.weight(.semibold))
                                                .tint(theme.accent(for: scheme))
                                        }

                                        if let active = activeOrNext {
                                            let status = lessonStatusText(for: active, now: now)
                                            VStack(alignment: .leading, spacing: 4) {
                                                Label(status, systemImage: "sparkles")
                                                    .font(.caption.weight(.semibold))
                                                    .foregroundColor(theme.accent(for: scheme))
                                                Text(active.discipline)
                                                    .font(.subheadline.weight(.medium))
                                                    .lineLimit(2)
                                            }
                                            .padding(12)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                            .background(
                                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                    .fill(theme.accent(for: scheme).opacity(0.14))
                                            )
                                        }

                                        if todayLessons.isEmpty {
                                            Text("Сегодня занятий нет — можно отдохнуть")
                                                .font(.subheadline)
                                                .foregroundStyle(.secondary)
                                                .padding(.vertical, 4)
                                        } else {
                                            VStack(spacing: 8) {
                                                ForEach(todayLessons) { lesson in
                                                    HStack(spacing: 10) {
                                                        VStack(alignment: .trailing, spacing: 1) {
                                                            Text(DateFormatUtils.formatTime(lesson.timeBegin))
                                                                .font(.caption.weight(.semibold))
                                                            Text(DateFormatUtils.formatTime(lesson.timeEnd))
                                                                .font(.caption2)
                                                                .foregroundStyle(.secondary)
                                                        }
                                                        .frame(width: 42, alignment: .trailing)

                                                        VStack(alignment: .leading, spacing: 2) {
                                                            Text(lesson.discipline)
                                                                .font(.caption.weight(.medium))
                                                                .lineLimit(2)
                                                            if let room = lesson.aud?.name, !room.isEmpty {
                                                                Text("ауд. \(room) · \(lesson.lessonType)")
                                                                    .font(.caption2)
                                                                    .foregroundStyle(.secondary)
                                                                    .lineLimit(1)
                                                            }
                                                        }
                                                        Spacer(minLength: 0)
                                                    }
                                                    .padding(10)
                                                    .background(
                                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                            .fill(Color.primary.opacity(0.05))
                                                    )
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            if cfg.showNextExam, let exam = nextExam {
                                Button(action: onGoToExams) {
                                    StyledCard(padding: 16) {
                                        HStack(spacing: 12) {
                                            ZStack {
                                                Circle()
                                                    .fill(theme.accent(for: scheme).opacity(0.18))
                                                    .frame(width: 40, height: 40)
                                                Image(systemName: "calendar.badge.clock")
                                                    .foregroundColor(theme.accent(for: scheme))
                                            }
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text("Ближайший рубеж · \(exam.typeName)")
                                                    .font(.caption2.weight(.semibold))
                                                    .foregroundColor(theme.accent(for: scheme))
                                                Text(exam.courseName)
                                                    .font(.subheadline.weight(.medium))
                                                    .foregroundColor(.primary)
                                                    .lineLimit(1)
                                                let meta = [DateFormatUtils.formatFullDate(exam.date), exam.room.map { "ауд. \($0)" }]
                                                    .compactMap { $0 }
                                                    .joined(separator: " · ")
                                                Text(meta)
                                                    .font(.caption2)
                                                    .foregroundStyle(.secondary)
                                            }
                                            Spacer()
                                            Image(systemName: "chevron.right")
                                                .font(.caption.weight(.semibold))
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(16)
                    }
                    .refreshable {
                        await vm.refreshCoreData()
                    }
                }
            }
        }
    }

    private func greetingText(for date: Date) -> String {
        let hour = Calendar.current.component(.hour, from: date)
        switch hour {
        case 5...11: return "Доброе утро"
        case 12...17: return "Добрый день"
        case 18...22: return "Добрый вечер"
        default: return "Доброй ночи"
        }
    }

    private func lessonStatusText(for lesson: ScheduleLessonDto, now: Date) -> String {
        let start = DateFormatUtils.parseDateTime(lesson.timeBegin)
        let end = DateFormatUtils.parseDateTime(lesson.timeEnd)
        if let start, let end, now >= start && now < end {
            let mins = max(1, Int(end.timeIntervalSince(now) / 60))
            return "Идёт сейчас · ещё \(mins) мин"
        }
        if let start {
            let mins = max(1, Int(start.timeIntervalSince(now) / 60))
            return mins >= 60 ? "Через \(mins / 60) ч \(mins % 60) мин" : "Через \(mins) мин"
        }
        return "Ближайшая пара"
    }
}

struct HomeCustomizeSheet: View {
    @EnvironmentObject var vm: AppViewModel
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Виджеты на главной") {
                    Toggle("Профиль, аватар и имя", isOn: $vm.homeConfig.showProfileCard)
                    Toggle("Расписание на сегодня", isOn: $vm.homeConfig.showTodaySchedule)
                    Toggle("Пропуски и посещаемость", isOn: $vm.homeConfig.showAttendance)
                    Toggle("Средний балл", isOn: $vm.homeConfig.showAverageGrade)
                    Toggle("Ближайший экзамен / зачёт", isOn: $vm.homeConfig.showNextExam)
                }
            }
            .navigationTitle("Настройка главной")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") { dismiss() }
                }
            }
        }
    }
}

struct AvatarCircleView: View {
    @EnvironmentObject var theme: ThemeManager
    @Environment(\.colorScheme) var scheme
    let image: UIImage?
    let name: String
    let size: CGFloat

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                let initials = name
                    .split(separator: " ")
                    .prefix(2)
                    .compactMap { $0.first.map { String($0).uppercased() } }
                    .joined()
                ZStack {
                    Circle().fill(theme.accent(for: scheme).opacity(0.2))
                    Text(initials.isEmpty ? "СК" : initials)
                        .font(.system(size: size * 0.36, weight: .semibold))
                        .foregroundColor(theme.accent(for: scheme))
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }
}
