import SwiftUI

private struct DonutSlice: Identifiable {
    let id: String
    let label: String
    let value: Int
    let color: Color
}

struct StatsView: View {
    @EnvironmentObject var vm: AppViewModel
    @EnvironmentObject var theme: ThemeManager
    @Environment(\.colorScheme) var scheme

    @State private var absencesExpanded: Bool = false
    @State private var gradesExpanded: Bool = false

    var body: some View {
        StyledBackdrop {
            let courses = vm.currentCourses
            if courses.isEmpty {
                VStack {
                    Text("Загрузите предметы, чтобы увидеть статистику")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .padding(24)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                let stats = AnalyticsCalculator.computeOverall(courses: courses, lessonsByTypeId: vm.lessonsByTypeId)

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        if vm.isSyncingStats {
                            StyledCard(padding: 14) {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("Синхронизация занятий: \(Int(vm.syncProgress * 100))%")
                                        .font(.caption.weight(.medium))
                                    ProgressView(value: max(0.05, vm.syncProgress))
                                        .tint(theme.accent(for: scheme))
                                }
                            }
                        }

                        // Row 1: Посещаемость + Раскрываемые Пропуски (н)
                        HStack(spacing: 12) {
                            metricTile(
                                title: "Посещаемость",
                                value: "\(stats.attendancePercent)%",
                                subtitle: "\(stats.present + stats.freeAttendance) из \(stats.totalMarked) пар",
                                color: stats.attendancePercent >= 80 ? theme.successColor(for: scheme) : theme.dangerColor(for: scheme)
                            )

                            Button {
                                withAnimation(.easeInOut(duration: 0.22)) {
                                    absencesExpanded.toggle()
                                }
                            } label: {
                                metricTile(
                                    title: "Пропуски (н)",
                                    value: "\(stats.unexcusedMissed)",
                                    subtitle: "у: \(stats.excusedMissed) · с: \(stats.freeAttendance)",
                                    color: stats.unexcusedMissed > 0 ? theme.dangerColor(for: scheme) : theme.successColor(for: scheme),
                                    expandable: true,
                                    expanded: absencesExpanded
                                )
                            }
                            .buttonStyle(.plain)
                        }

                        if absencesExpanded {
                            absencesBreakdownCard(stats: stats)
                                .transition(.opacity.combined(with: .move(edge: .top)))
                        }

                        // Row 2: Раскрываемый Средний балл + Баллы
                        HStack(spacing: 12) {
                            Button {
                                withAnimation(.easeInOut(duration: 0.22)) {
                                    gradesExpanded.toggle()
                                }
                            } label: {
                                metricTile(
                                    title: "Средний балл",
                                    value: stats.averageGrade.map { String(format: "%.2f", $0) } ?? "—",
                                    subtitle: stats.gradedCount > 0 ? "оценок: \(stats.gradedCount)" : "нет оценок",
                                    color: theme.accent(for: scheme),
                                    expandable: true,
                                    expanded: gradesExpanded
                                )
                            }
                            .buttonStyle(.plain)

                            metricTile(
                                title: "Баллы",
                                value: String(format: "%.1f", stats.totalGainedScore),
                                subtitle: String(format: "КТ: %d · штраф -%.1f", stats.checkpointsCount, stats.totalPenaltyScore),
                                color: Color.purple
                            )
                        }

                        if gradesExpanded {
                            gradesBreakdownCard(stats: stats)
                                .transition(.opacity.combined(with: .move(edge: .top)))
                        }

                        Text("По предметам · \(vm.currentTerm?.name ?? "") семестр")
                            .font(.headline)
                            .padding(.top, 6)
                            .padding(.leading, 4)

                        ForEach(stats.bySubject) { item in
                            subjectStatsCard(item: item)
                        }

                        Button {
                            Task { await vm.syncAllCurrentLessons(force: true) }
                        } label: {
                            Text(vm.isSyncingStats ? "Обновляем..." : "Пересчитать все предметы")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .frame(height: 46)
                                .background(Capsule().fill(theme.accent(for: scheme).opacity(0.16)))
                                .foregroundColor(theme.accent(for: scheme))
                        }
                        .disabled(vm.isSyncingStats)
                        .padding(.top, 4)
                    }
                    .padding(16)
                }
                .refreshable {
                    await vm.syncAllCurrentLessons(force: true)
                }
            }
        }
    }

    @ViewBuilder
    private func metricTile(
        title: String,
        value: String,
        subtitle: String,
        color: Color,
        expandable: Bool = false,
        expanded: Bool = false
    ) -> some View {
        StyledCard(padding: 15) {
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(title)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    if expandable {
                        Image(systemName: "chevron.down")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .rotationEffect(.degrees(expanded ? 180 : 0))
                    }
                }
                Text(value)
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundColor(color)
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }

    @ViewBuilder
    private func absencesBreakdownCard(stats: OverallAnalytics) -> some View {
        let colPresent = theme.successColor(for: scheme)
        let colUnexcused = theme.dangerColor(for: scheme)
        let colExcused = theme.warningColor(for: scheme)
        let colFree = theme.infoColor(for: scheme)
        let palette: [Color] = [
            Color(hex: 0xEF5350),
            Color(hex: 0xFFA726),
            Color(hex: 0xAB47BC),
            Color(hex: 0x42A5F5),
            Color(hex: 0x26A69A),
            Color(hex: 0x90A4AE)
        ]

        let totalAbs = stats.unexcusedMissed + stats.excusedMissed
        let withAbs = stats.bySubject
            .filter { ($0.unexcusedMissed + $0.excusedMissed) > 0 }
            .sorted { ($0.unexcusedMissed + $0.excusedMissed) > ($1.unexcusedMissed + $1.excusedMissed) }

        let slices: [DonutSlice] = {
            if totalAbs == 0 {
                return [
                    DonutSlice(id: "present", label: "Был", value: stats.present, color: colPresent),
                    DonutSlice(id: "free", label: "Своб.", value: stats.freeAttendance, color: colFree)
                ].filter { $0.value > 0 }
            }
            if withAbs.count <= 5 {
                return withAbs.enumerated().map { idx, s in
                    DonutSlice(id: "\(s.id)", label: s.course.name, value: s.unexcusedMissed + s.excusedMissed, color: palette[idx % palette.count])
                }
            }
            let top = withAbs.prefix(5).enumerated().map { idx, s in
                DonutSlice(id: "\(s.id)", label: s.course.name, value: s.unexcusedMissed + s.excusedMissed, color: palette[idx])
            }
            let rest = withAbs.dropFirst(5).reduce(0) { $0 + $1.unexcusedMissed + $1.excusedMissed }
            return top + [DonutSlice(id: "rest", label: "Остальные (\(withAbs.count - 5))", value: rest, color: palette[5])]
        }()

        let totalM = max(1, stats.totalMarked)
        let detailed = stats.bySubject.filter { $0.unexcusedMissed > 0 || $0.excusedMissed > 0 || $0.freeAttendance > 0 }

        StyledCard(padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                Text(totalAbs > 0 ? "Пропуски по предметам" : "Статистика посещений")
                    .font(.subheadline.weight(.semibold))

                HStack(spacing: 16) {
                    DonutChartView(
                        slices: slices,
                        centerValue: "\(totalAbs)",
                        centerLabel: totalAbs > 0 ? "пропусков" : "идеально",
                        centerColor: totalAbs > 0 ? colUnexcused : colPresent
                    )
                    .frame(width: 118, height: 118)

                    VStack(alignment: .leading, spacing: 7) {
                        if totalAbs > 0 {
                            ForEach(slices) { sl in
                                let pct = Int((Double(sl.value) * 100.0 / Double(max(1, totalAbs))).rounded())
                                HStack {
                                    Circle().fill(sl.color).frame(width: 8, height: 8)
                                    Text(sl.label)
                                        .font(.caption2)
                                        .lineLimit(1)
                                    Spacer(minLength: 4)
                                    Text("\(pct)% (\(sl.value))")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundColor(sl.color)
                                }
                            }
                        } else {
                            Text("Пропусков нет! Все отмеченные пары посещены.")
                                .font(.caption)
                                .foregroundColor(colPresent)
                        }
                    }
                }

                Divider()

                // 2x2 сетка статусов: Был / Неуваж. (н) / Уваж. (у) / Свободное (с)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                    categoryBadge("Был", stats.present, Int((Double(stats.present) * 100 / Double(totalM)).rounded()), colPresent)
                    categoryBadge("Неуваж. (н)", stats.unexcusedMissed, Int((Double(stats.unexcusedMissed) * 100 / Double(totalM)).rounded()), colUnexcused)
                    categoryBadge("Уваж. (у)", stats.excusedMissed, Int((Double(stats.excusedMissed) * 100 / Double(totalM)).rounded()), colExcused)
                    categoryBadge("Своб. (с)", stats.freeAttendance, Int((Double(stats.freeAttendance) * 100 / Double(totalM)).rounded()), colFree)
                }

                if !detailed.isEmpty {
                    Divider()
                    Text("Детализация по предметам")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    VStack(spacing: 8) {
                        ForEach(detailed) { subj in
                            HStack {
                                Text(subj.course.name)
                                    .font(.caption)
                                    .lineLimit(2)
                                Spacer(minLength: 6)
                                HStack(spacing: 4) {
                                    if subj.unexcusedMissed > 0 { miniTag("н: \(subj.unexcusedMissed)", colUnexcused) }
                                    if subj.excusedMissed > 0 { miniTag("у: \(subj.excusedMissed)", colExcused) }
                                    if subj.freeAttendance > 0 { miniTag("с: \(subj.freeAttendance)", colFree) }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func gradesBreakdownCard(stats: OverallAnalytics) -> some View {
        let col5 = theme.successColor(for: scheme)
        let col4 = theme.infoColor(for: scheme)
        let col3 = theme.warningColor(for: scheme)
        let col2 = theme.dangerColor(for: scheme)

        let entries: [(Int, String, Color)] = [
            (5, "Отлично (5)", col5),
            (4, "Хорошо (4)", col4),
            (3, "Удовл. (3)", col3),
            (2, "Неудовл. (2)", col2)
        ]
        let slices = entries.compactMap { grade, label, col -> DonutSlice? in
            let cnt = stats.gradeCounts[grade] ?? 0
            return cnt > 0 ? DonutSlice(id: "\(grade)", label: label, value: cnt, color: col) : nil
        }
        let gradedSubjects = stats.bySubject
            .filter { !$0.numericGrades.isEmpty }
            .sorted { ($0.averageGrade ?? 0) > ($1.averageGrade ?? 0) }

        StyledCard(padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                Text("Распределение оценок")
                    .font(.subheadline.weight(.semibold))

                HStack(spacing: 16) {
                    DonutChartView(
                        slices: slices,
                        centerValue: stats.averageGrade.map { String(format: "%.2f", $0) } ?? "—",
                        centerLabel: stats.gradedCount > 0 ? "\(stats.gradedCount) оц." : "нет данных",
                        centerColor: .primary
                    )
                    .frame(width: 118, height: 118)

                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(entries, id: \.0) { grade, label, col in
                            let cnt = stats.gradeCounts[grade] ?? 0
                            let pct = stats.gradedCount > 0 ? Int((Double(cnt) * 100.0 / Double(stats.gradedCount)).rounded()) : 0
                            HStack {
                                Circle().fill(col).frame(width: 8, height: 8)
                                Text(label).font(.caption)
                                Spacer()
                                Text("\(pct)% (\(cnt))")
                                    .font(.caption.weight(.semibold))
                                    .foregroundColor(cnt > 0 ? col : .secondary)
                            }
                        }
                    }
                }

                if !gradedSubjects.isEmpty {
                    Divider()
                    Text("Оценки по предметам")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    VStack(spacing: 10) {
                        ForEach(gradedSubjects) { subj in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(subj.course.name)
                                        .font(.caption.weight(.medium))
                                    Spacer()
                                    if let avg = subj.averageGrade {
                                        Text(String(format: "ср. %.2f", avg))
                                            .font(.caption2.weight(.semibold))
                                            .foregroundColor(theme.accent(for: scheme))
                                    }
                                }
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 5) {
                                        ForEach(Array(subj.numericGrades.enumerated()), id: \.offset) { _, g in
                                            let gCol = g == 5 ? col5 : (g == 4 ? col4 : (g == 3 ? col3 : col2))
                                            miniTag("\(g)", gCol)
                                        }
                                    }
                                }
                            }
                        }
                    }
                } else {
                    Text("Пока нет выставленных числовых оценок (2–5).")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    @ViewBuilder
    private func subjectStatsCard(item: SubjectAnalytics) -> some View {
        let barColor: Color = {
            if item.attendancePercent >= 85 { return theme.successColor(for: scheme) }
            if item.attendancePercent >= 65 { return theme.warningColor(for: scheme) }
            return theme.dangerColor(for: scheme)
        }()

        StyledCard(padding: 15) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top) {
                    Text(item.course.name)
                        .font(.subheadline.weight(.medium))
                    Spacer(minLength: 8)
                    Text("\(item.attendancePercent)%")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(barColor)
                }

                ProgressView(value: Double(item.attendancePercent) / 100.0)
                    .tint(barColor)

                HStack {
                    Text("Был: \(item.present) · н: \(item.unexcusedMissed) · у: \(item.excusedMissed)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Spacer()
                    if item.gainedScore > 0 {
                        Text(String(format: "+%.1f б.", item.gainedScore))
                            .font(.caption2.weight(.semibold))
                            .foregroundColor(theme.accent(for: scheme))
                    }
                }
            }
        }
    }

    private func categoryBadge(_ title: String, _ count: Int, _ pct: Int, _ color: Color) -> some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text("\(title): \(count) (\(pct)%)")
                .font(.caption2.weight(.semibold))
                .foregroundColor(color)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Capsule().fill(color.opacity(0.14)))
    }

    private func miniTag(_ text: String, _ color: Color) -> some View {
        Text(text)
            .font(.caption2.weight(.bold))
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(Capsule().fill(color.opacity(0.16)))
            .foregroundColor(color)
    }
}

private struct DonutChartView: View {
    let slices: [DonutSlice]
    let centerValue: String
    let centerLabel: String
    let centerColor: Color

    var body: some View {
        let total = max(1, slices.reduce(0) { $0 + $1.value })
        let segments: [(Double, Double, Color)] = {
            var res: [(Double, Double, Color)] = []
            var cursor = 0.0
            let gap = slices.count > 1 ? 0.014 : 0.0
            for s in slices {
                let frac = Double(s.value) / Double(total)
                let start = cursor + gap / 2.0
                let end = max(start + 0.005, cursor + frac - gap / 2.0)
                res.append((start, end, s.color))
                cursor += frac
            }
            return res
        }()

        ZStack {
            Circle()
                .stroke(Color.primary.opacity(0.09), lineWidth: 14)

            ForEach(Array(segments.enumerated()), id: \.offset) { _, seg in
                Circle()
                    .trim(from: seg.0, to: seg.1)
                    .stroke(seg.2, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }

            VStack(spacing: 1) {
                Text(centerValue)
                    .font(.title3.weight(.bold))
                    .foregroundColor(centerColor)
                Text(centerLabel)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(7)
    }
}
