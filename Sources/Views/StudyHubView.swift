import SwiftUI

enum StudySection: String, CaseIterable, Identifiable {
    case subjects
    case exams

    var id: String { rawValue }
    var label: String {
        switch self {
        case .subjects: return "Предметы"
        case .exams: return "Сессия"
        }
    }
}

struct StudyHubView: View {
    @Binding var section: StudySection
    @EnvironmentObject var vm: AppViewModel
    @EnvironmentObject var theme: ThemeManager
    @Environment(\.colorScheme) var scheme

    var body: some View {
        StyledBackdrop {
            VStack(spacing: 0) {
                Picker("Раздел", selection: $section) {
                    ForEach(StudySection.allCases) { item in
                        Text(item.label).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 6)

                if section == .subjects {
                    StudiesSubView()
                } else {
                    ExamsSubView()
                }
            }
        }
    }
}

private struct StudiesSubView: View {
    @EnvironmentObject var vm: AppViewModel
    @EnvironmentObject var theme: ThemeManager
    @Environment(\.colorScheme) var scheme

    @State private var selectedTermId: Int64?
    @State private var expandedCourseId: Int64?

    var body: some View {
        if vm.studiesVm == nil && vm.isRefreshing {
            Spacer()
            ProgressView()
            Spacer()
        } else if let spec = vm.currentSpeciality {
            let allTerms: [(String, TermDto)] = spec.academicYears.flatMap { y in y.terms.map { (y.name, $0) } }
            let defaultId = allTerms.first(where: { $0.1.isCurrent })?.1.id ?? allTerms.first?.1.id
            let activeTermId = selectedTermId ?? defaultId
            let activeTerm = allTerms.first(where: { $0.1.id == activeTermId })?.1
            let courses = activeTerm?.courses ?? (activeTermId.flatMap { vm.termCoursesCache[$0] } ?? [])

            VStack(spacing: 0) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(allTerms, id: \.1.id) { yearName, term in
                            let selected = term.id == activeTermId
                            Button {
                                selectedTermId = term.id
                                expandedCourseId = nil
                                if term.courses == nil {
                                    Task { await vm.loadTermCourses(studentId: spec.id, termId: term.id) }
                                }
                            } label: {
                                let suffix = term.isCurrent ? " · тек." : ""
                                Text("\(term.name) сем (\(yearName) к.)\(suffix)")
                                    .font(.caption.weight(selected ? .semibold : .regular))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(
                                        Capsule().fill(selected ? theme.accent(for: scheme) : Color.primary.opacity(0.08))
                                    )
                                    .foregroundColor(
                                        selected ? (theme.palette == .amoledMono && scheme == .dark ? .black : .white) : .primary
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 6)
                }

                if courses.isEmpty {
                    Spacer()
                    Text("В этом семестре предметы пока не опубликованы")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .padding(24)
                    Spacer()
                } else {
                    ScrollView {
                        LazyVStack(spacing: 10) {
                            ForEach(courses) { course in
                                CourseExpandableCard(
                                    course: course,
                                    studentId: spec.id,
                                    isExpanded: expandedCourseId == course.id,
                                    onToggle: {
                                        withAnimation(.easeInOut(duration: 0.2)) {
                                            expandedCourseId = (expandedCourseId == course.id) ? nil : course.id
                                        }
                                    }
                                )
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                    }
                    .refreshable {
                        await vm.refreshCoreData()
                    }
                }
            }
        } else {
            Spacer()
            Text("Список предметов пока пуст")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
        }
    }
}

private struct CourseExpandableCard: View {
    @EnvironmentObject var vm: AppViewModel
    @EnvironmentObject var theme: ThemeManager
    @Environment(\.colorScheme) var scheme

    let course: CourseDto
    let studentId: Int64
    let isExpanded: Bool
    let onToggle: () -> Void

    @State private var selectedTypeId: Int64?

    var body: some View {
        let visibleTypes = course.lessonTypes.filter { !$0.isSelfStudy }
        let defaultType = (visibleTypes.isEmpty ? course.lessonTypes : visibleTypes).first?.id
        let activeTypeId = selectedTypeId ?? defaultType
        let controlType = course.lessonTypes.first(where: { $0.isExamOrCredit })?.name
        let unexcused = course.lessonTypes
            .filter { !$0.isSelfStudy && !$0.isExamOrCredit }
            .flatMap { vm.lessonsByTypeId[$0.id] ?? [] }
            .filter { ![1, 2, 3].contains($0.attendance) }
            .count

        StyledCard(padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Button(action: onToggle) {
                    HStack(alignment: .center, spacing: 10) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(course.name)
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(.primary)
                                .multilineTextAlignment(.leading)

                            HStack(spacing: 8) {
                                if let controlType {
                                    Text(controlType)
                                        .font(.caption2.weight(.medium))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(Capsule().fill(Color.primary.opacity(0.08)))
                                }
                                if course.maxRating > 0 {
                                    Text(String(format: "Рейтинг %.1f/%d", course.currentRating, Int(course.maxRating)))
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                if unexcused > 0 {
                                    Text("н: \(unexcused)")
                                        .font(.caption2.weight(.bold))
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2)
                                        .background(Capsule().fill(theme.dangerColor(for: scheme).opacity(0.16)))
                                        .foregroundColor(theme.dangerColor(for: scheme))
                                }
                            }
                        }
                        Spacer()
                        Image(systemName: "chevron.down")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .rotationEffect(.degrees(isExpanded ? 180 : 0))
                    }
                    .padding(16)
                }
                .buttonStyle(.plain)

                if isExpanded {
                    Divider().padding(.horizontal, 16)

                    VStack(alignment: .leading, spacing: 10) {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(course.lessonTypes) { lt in
                                    let sel = lt.id == activeTypeId
                                    Button {
                                        selectedTypeId = lt.id
                                        Task { await vm.loadLessons(studentId: studentId, lessonTypeId: lt.id) }
                                    } label: {
                                        Text(lt.name)
                                            .font(.caption2.weight(sel ? .semibold : .regular))
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 6)
                                            .background(Capsule().fill(sel ? theme.accent(for: scheme).opacity(0.20) : Color.primary.opacity(0.07)))
                                            .foregroundColor(sel ? theme.accent(for: scheme) : .primary)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }

                        if let typeId = activeTypeId {
                            if let lessons = vm.lessonsByTypeId[typeId] {
                                if lessons.isEmpty {
                                    Text("Занятий по этому виду нет")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .padding(.vertical, 4)
                                } else {
                                    VStack(spacing: 6) {
                                        ForEach(lessons) { lesson in
                                            lessonRow(lesson)
                                        }
                                    }
                                }
                            } else {
                                HStack {
                                    Spacer()
                                    ProgressView().padding(.vertical, 8)
                                    Spacer()
                                }
                                .task(id: typeId) {
                                    await vm.loadLessons(studentId: studentId, lessonTypeId: typeId)
                                }
                            }
                        }
                    }
                    .padding(16)
                }
            }
        }
    }

    @ViewBuilder
    private func lessonRow(_ lesson: LessonDto) -> some View {
        let (attText, attColor): (String, Color) = {
            switch lesson.attendance {
            case 1: return ("Был", theme.successColor(for: scheme))
            case 2: return ("Уваж.", theme.warningColor(for: scheme))
            case 3: return ("Своб.", theme.infoColor(for: scheme))
            default: return ("н", theme.dangerColor(for: scheme))
            }
        }()

        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text(DateFormatUtils.formatFullDate(lesson.date))
                        .font(.caption.weight(.medium))
                    if let room = lesson.room, !room.isEmpty {
                        Text("· ауд. \(room)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    if lesson.isCheckpoint {
                        Circle()
                            .fill(theme.accent(for: scheme))
                            .frame(width: 6, height: 6)
                    }
                }
                if let sub = (lesson.theme?.isEmpty == false ? lesson.theme : lesson.name), !sub.isEmpty {
                    Text(sub)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                if let hw = lesson.homeWork, !hw.isEmpty {
                    Text("ДЗ: \(hw)")
                        .font(.caption2)
                        .foregroundColor(theme.accent(for: scheme))
                }
            }
            Spacer(minLength: 4)

            if lesson.gainedScore > 0 || lesson.penaltyScore > 0 {
                VStack(alignment: .trailing, spacing: 1) {
                    if lesson.gainedScore > 0 {
                        Text(String(format: "+%.1f", lesson.gainedScore))
                            .font(.caption2.weight(.semibold))
                            .foregroundColor(theme.successColor(for: scheme))
                    }
                    if lesson.penaltyScore > 0 {
                        Text(String(format: "-%.1f", lesson.penaltyScore))
                            .font(.caption2)
                            .foregroundColor(theme.dangerColor(for: scheme))
                    }
                }
            }

            if let gradeText = lesson.gradeText, !gradeText.isEmpty {
                Text(gradeText)
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(theme.accent(for: scheme).opacity(0.18)))
                    .foregroundColor(theme.accent(for: scheme))
            }

            Text(attText)
                .font(.caption2.weight(.bold))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(attColor.opacity(0.16)))
                .foregroundColor(attColor)
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Color.primary.opacity(0.05))
        )
    }
}

private struct ExamsSubView: View {
    @EnvironmentObject var vm: AppViewModel
    @EnvironmentObject var theme: ThemeManager
    @Environment(\.colorScheme) var scheme

    var body: some View {
        let exams = AnalyticsCalculator.extractExams(courses: vm.currentCourses, lessonsByTypeId: vm.lessonsByTypeId)

        if exams.isEmpty {
            Spacer()
            Text(vm.isSyncingStats ? "Загружаем данные сессии..." : "Экзамены и зачёты не найдены")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .padding(24)
            Spacer()
        } else {
            let examsCount = exams.filter { $0.typeName.lowercased().contains("экзамен") }.count
            let creditsCount = exams.count - examsCount
            let passedCount = exams.filter { !($0.gradeText?.isEmpty ?? true) || $0.grade > 0 }.count

            ScrollView {
                LazyVStack(spacing: 10) {
                    StyledCard(padding: 18) {
                        HStack {
                            sessionCounter("Экзамены", "\(examsCount)")
                            Spacer()
                            sessionCounter("Зачёты", "\(creditsCount)")
                            Spacer()
                            sessionCounter("Сдано", "\(passedCount) / \(exams.count)")
                        }
                    }

                    ForEach(exams) { exam in
                        let isExam = exam.typeName.lowercased().contains("экзамен")
                        let badgeColor = isExam ? theme.dangerColor(for: scheme) : theme.accent(for: scheme)
                        let resultLabel = exam.gradeText ?? (exam.grade > 0 ? "\(exam.grade)" : nil)

                        StyledCard(padding: 16) {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text(exam.typeName)
                                        .font(.caption2.weight(.semibold))
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 4)
                                        .background(Capsule().fill(badgeColor.opacity(0.16)))
                                        .foregroundColor(badgeColor)
                                    Spacer()
                                    Text(DateFormatUtils.formatFullDate(exam.date))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }

                                Text(exam.courseName)
                                    .font(.subheadline.weight(.semibold))

                                HStack {
                                    let metaParts: [String] = [
                                        exam.room.map { "ауд. \($0)" },
                                        exam.teacher,
                                        exam.maxRating > 0 ? String(format: "рейтинг %.1f/%d", exam.currentRating, Int(exam.maxRating)) : nil
                                    ].compactMap { $0 }

                                    Text(metaParts.isEmpty ? "Аудитория и оценка появятся перед сессией" : metaParts.joined(separator: " · "))
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)

                                    Spacer(minLength: 6)

                                    if let resultLabel {
                                        Text(resultLabel)
                                            .font(.caption.weight(.bold))
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 4)
                                            .background(Capsule().fill(theme.successColor(for: scheme).opacity(0.16)))
                                            .foregroundColor(theme.successColor(for: scheme))
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
            }
            .refreshable {
                await vm.syncAllCurrentLessons(force: true)
            }
        }
    }

    private func sessionCounter(_ label: String, _ value: String) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.title2.weight(.semibold))
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}
