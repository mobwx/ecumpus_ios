import SwiftUI

struct ScheduleView: View {
    @EnvironmentObject var vm: AppViewModel
    @EnvironmentObject var theme: ThemeManager
    @Environment(\.colorScheme) var scheme

    var body: some View {
        StyledBackdrop {
            TimelineView(.periodic(from: Date(), by: 60)) { context in
                let now = context.date
                let weeks = vm.scheduleVm?.weeks ?? []
                let currentWeek = weeks.indices.contains(vm.selectedWeekIndex) ? weeks[vm.selectedWeekIndex] : nil
                let days = vm.weekDaysCache[vm.selectedWeekIndex] ?? vm.scheduleVm?.weekdays ?? []
                let todayLessons = days.first(where: { DateFormatUtils.isSameDay($0.date, as: now) })?.lessons ?? []
                let activeOrNext = todayLessons.first { lesson in
                    guard let end = DateFormatUtils.parseDateTime(lesson.timeEnd) else { return false }
                    return now < end
                }

                VStack(spacing: 0) {
                    if let currentWeek {
                        StyledCard(padding: 8) {
                            HStack {
                                Button {
                                    Task { await vm.selectWeek(vm.selectedWeekIndex - 1) }
                                } label: {
                                    Image(systemName: "chevron.left")
                                        .font(.body.weight(.semibold))
                                        .frame(width: 36, height: 36)
                                }
                                .disabled(vm.selectedWeekIndex <= 0 || vm.isLoadingWeek)

                                Spacer()

                                VStack(spacing: 2) {
                                    Text(DateFormatUtils.formatWeekRange(begin: currentWeek.dateBegin, end: currentWeek.dateEnd))
                                        .font(.subheadline.weight(.semibold))
                                    HStack(spacing: 8) {
                                        Text(currentWeek.number == 1 ? "I неделя" : "II неделя")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                        if let sch = vm.scheduleVm, vm.selectedWeekIndex != sch.currentWeekIndex {
                                            Button("Сегодня") {
                                                Task { await vm.selectWeek(sch.currentWeekIndex) }
                                            }
                                            .font(.caption2.weight(.semibold))
                                        }
                                    }
                                }

                                Spacer()

                                Button {
                                    Task { await vm.selectWeek(vm.selectedWeekIndex + 1) }
                                } label: {
                                    Image(systemName: "chevron.right")
                                        .font(.body.weight(.semibold))
                                        .frame(width: 36, height: 36)
                                }
                                .disabled(vm.selectedWeekIndex >= weeks.count - 1 || vm.isLoadingWeek)
                            }
                        }
                        .tint(theme.accent(for: scheme))
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                        .padding(.bottom, 6)
                    }

                    if vm.isLoadingWeek || (vm.isRefreshing && vm.scheduleVm == nil) {
                        Spacer()
                        ProgressView()
                        Spacer()
                    } else if days.isEmpty {
                        Spacer()
                        Text("На эту неделю расписание не выставлено")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .padding(24)
                        Spacer()
                    } else {
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 14) {
                                if let active = activeOrNext, vm.scheduleVm?.currentWeekIndex == vm.selectedWeekIndex {
                                    nowLessonHero(lesson: active, now: now)
                                }

                                ForEach(days, id: \.date) { day in
                                    let isToday = DateFormatUtils.isSameDay(day.date, as: now)
                                    VStack(alignment: .leading, spacing: 8) {
                                        HStack {
                                            Text("\(day.weekDay), \(DateFormatUtils.formatShortDate(day.date))")
                                                .font(.headline)
                                                .foregroundColor(isToday ? theme.accent(for: scheme) : .primary)
                                            Spacer()
                                            if isToday {
                                                Text("Сегодня")
                                                    .font(.caption2.weight(.semibold))
                                                    .padding(.horizontal, 10)
                                                    .padding(.vertical, 4)
                                                    .background(Capsule().fill(theme.accent(for: scheme).opacity(0.18)))
                                                    .foregroundColor(theme.accent(for: scheme))
                                            }
                                        }
                                        .padding(.horizontal, 4)
                                        .padding(.top, 4)

                                        ForEach(day.lessons) { lesson in
                                            lessonCard(lesson: lesson)
                                        }
                                    }
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                        }
                        .refreshable {
                            await vm.refreshCoreData()
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func nowLessonHero(lesson: ScheduleLessonDto, now: Date) -> some View {
        let start = DateFormatUtils.parseDateTime(lesson.timeBegin)
        let end = DateFormatUtils.parseDateTime(lesson.timeEnd)
        let isOngoing = (start != nil && end != nil && now >= start! && now < end!)
        let progress: Double? = {
            guard isOngoing, let s = start, let e = end else { return nil }
            let total = max(60.0, e.timeIntervalSince(s))
            return min(max(now.timeIntervalSince(s) / total, 0.0), 1.0)
        }()
        let status: String = {
            if isOngoing, let e = end {
                let mins = max(1, Int(e.timeIntervalSince(now) / 60))
                return "Идёт сейчас · осталось \(mins) мин"
            }
            if let s = start {
                let mins = max(1, Int(s.timeIntervalSince(now) / 60))
                return mins >= 60 ? "Через \(mins / 60) ч \(mins % 60) мин" : "Через \(mins) мин"
            }
            return "Ближайшая пара"
        }()

        StyledCard(padding: 18) {
            VStack(alignment: .leading, spacing: 8) {
                Label(status, systemImage: "sparkles")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(theme.accent(for: scheme).opacity(0.16)))
                    .foregroundColor(theme.accent(for: scheme))

                Text(lesson.discipline)
                    .font(.title3.weight(.semibold))

                let timeRange = "\(DateFormatUtils.formatTime(lesson.timeBegin)) – \(DateFormatUtils.formatTime(lesson.timeEnd))"
                let roomPart = (lesson.aud?.name.isEmpty == false) ? " · ауд. \(lesson.aud!.name)" : ""
                Text(timeRange + roomPart)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                if let progress {
                    ProgressView(value: progress)
                        .tint(theme.accent(for: scheme))
                        .padding(.top, 2)
                }
            }
        }
    }

    @ViewBuilder
    private func lessonCard(lesson: ScheduleLessonDto) -> some View {
        let subgroup = lesson.groups.first?.subgroup.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let pairLabel = lesson.pairNumberEnd > lesson.pairNumberStart
            ? "\(lesson.pairNumberStart)-\(lesson.pairNumberEnd)"
            : "\(lesson.pairNumberStart)"
        let lower = lesson.lessonType.lowercased()
        let stripColor: Color = {
            if lower.contains("лекц") { return theme.accent(for: scheme) }
            if lower.contains("лаб") { return Color.purple }
            if lower.contains("экзамен") || lower.contains("зач") { return theme.dangerColor(for: scheme) }
            return Color.secondary
        }()
        let shortType: String = {
            if lower.contains("практич") { return "Практика" }
            if lower.contains("лаборатор") { return "Лабораторная" }
            if lower.contains("лекц") { return "Лекция" }
            return lesson.lessonType
        }()

        StyledCard(padding: 14) {
            HStack(alignment: .top, spacing: 11) {
                VStack(alignment: .trailing, spacing: 2) {
                    Text(DateFormatUtils.formatTime(lesson.timeBegin))
                        .font(.subheadline.weight(.semibold))
                    Text(DateFormatUtils.formatTime(lesson.timeEnd))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text("\(pairLabel) пара")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .padding(.top, 4)
                }
                .frame(width: 48, alignment: .trailing)

                Capsule()
                    .fill(stripColor.opacity(0.85))
                    .frame(width: 3.5, height: 50)

                VStack(alignment: .leading, spacing: 6) {
                    Text(lesson.discipline)
                        .font(.subheadline.weight(.medium))
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 6) {
                        Text(shortType)
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(stripColor.opacity(0.16)))
                            .foregroundColor(stripColor)

                        if let room = lesson.aud?.name, !room.isEmpty {
                            Label(room, systemImage: "mappin.and.ellipse")
                                .font(.caption2)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(Color.primary.opacity(0.07)))
                        }

                        if !subgroup.isEmpty {
                            Text("подгр. \(subgroup)")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }

                    if let teacher = lesson.teacher?.name.trimmingCharacters(in: .whitespacesAndNewlines), !teacher.isEmpty {
                        Label(teacher, systemImage: "person.fill")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }
}
