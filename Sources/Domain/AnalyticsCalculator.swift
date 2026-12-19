import Foundation

struct SubjectAnalytics: Identifiable, Hashable, Sendable {
    var id: Int64 { course.id }
    let course: CourseDto
    let totalMarked: Int
    let present: Int
    let unexcusedMissed: Int
    let excusedMissed: Int
    let freeAttendance: Int
    let gainedScore: Double
    let lostScore: Double
    let penaltyScore: Double
    let checkpointsCount: Int
    let numericGrades: [Int]

    var attendancePercent: Int {
        totalMarked > 0 ? ((present + freeAttendance) * 100) / totalMarked : 100
    }

    var averageGrade: Double? {
        guard !numericGrades.isEmpty else { return nil }
        return Double(numericGrades.reduce(0, +)) / Double(numericGrades.count)
    }
}

struct OverallAnalytics: Sendable {
    let totalMarked: Int
    let present: Int
    let unexcusedMissed: Int
    let excusedMissed: Int
    let freeAttendance: Int
    let attendancePercent: Int
    let totalGainedScore: Double
    let totalPenaltyScore: Double
    let checkpointsCount: Int
    let averageGrade: Double?
    let gradedCount: Int
    let gradeCounts: [Int: Int]
    let bySubject: [SubjectAnalytics]
}

struct ExamItem: Identifiable, Hashable, Sendable {
    var id: Int64 { lessonTypeId }
    let courseName: String
    let typeName: String
    let lessonTypeId: Int64
    let currentRating: Double
    let maxRating: Double
    let date: String?
    let room: String?
    let teacher: String?
    let gradeText: String?
    let grade: Int
    let gainedScore: Double
}

struct TeacherSummary: Identifiable, Hashable, Sendable {
    var id: String { name }
    let name: String
    let subjects: [String]
}

enum AnalyticsCalculator {
    static func computeOverall(
        courses: [CourseDto],
        lessonsByTypeId: [Int64: [LessonDto]]
    ) -> OverallAnalytics {
        let subjects: [SubjectAnalytics] = courses.map { course in
            let classTypes = course.lessonTypes.filter { !$0.isSelfStudy }
            let allLessons = classTypes.flatMap { lessonsByTypeId[$0.id] ?? [] }
            let attendanceLessons = course.lessonTypes
                .filter { !$0.isSelfStudy && !$0.isExamOrCredit }
                .flatMap { lessonsByTypeId[$0.id] ?? [] }
                .filter { isPastOrMarked($0) }

            let present = attendanceLessons.filter { $0.attendance == 1 }.count
            let excused = attendanceLessons.filter { $0.attendance == 2 }.count
            let free = attendanceLessons.filter { $0.attendance == 3 }.count
            let unexcused = attendanceLessons.filter { ![1, 2, 3].contains($0.attendance) }.count
            let numericGrades = allLessons.compactMap { extractNumericGrade($0) }

            return SubjectAnalytics(
                course: course,
                totalMarked: attendanceLessons.count,
                present: present,
                unexcusedMissed: unexcused,
                excusedMissed: excused,
                freeAttendance: free,
                gainedScore: allLessons.reduce(0.0) { $0 + $1.gainedScore },
                lostScore: allLessons.reduce(0.0) { $0 + $1.lostScore },
                penaltyScore: allLessons.reduce(0.0) { $0 + $1.penaltyScore },
                checkpointsCount: allLessons.filter { $0.isCheckpoint }.count,
                numericGrades: numericGrades
            )
        }

        let totalMarked = subjects.reduce(0) { $0 + $1.totalMarked }
        let present = subjects.reduce(0) { $0 + $1.present }
        let unexcused = subjects.reduce(0) { $0 + $1.unexcusedMissed }
        let excused = subjects.reduce(0) { $0 + $1.excusedMissed }
        let free = subjects.reduce(0) { $0 + $1.freeAttendance }
        let percent = totalMarked > 0 ? ((present + free) * 100) / totalMarked : 100
        let allGrades = subjects.flatMap { $0.numericGrades }
        let avgGrade: Double? = allGrades.isEmpty ? nil : Double(allGrades.reduce(0, +)) / Double(allGrades.count)
        let gradeCounts: [Int: Int] = [
            5: allGrades.filter { $0 == 5 }.count,
            4: allGrades.filter { $0 == 4 }.count,
            3: allGrades.filter { $0 == 3 }.count,
            2: allGrades.filter { $0 == 2 }.count
        ]

        let sortedSubjects = subjects.sorted { lhs, rhs in
            if lhs.unexcusedMissed != rhs.unexcusedMissed { return lhs.unexcusedMissed > rhs.unexcusedMissed }
            if lhs.excusedMissed != rhs.excusedMissed { return lhs.excusedMissed > rhs.excusedMissed }
            return lhs.course.name < rhs.course.name
        }

        return OverallAnalytics(
            totalMarked: totalMarked,
            present: present,
            unexcusedMissed: unexcused,
            excusedMissed: excused,
            freeAttendance: free,
            attendancePercent: percent,
            totalGainedScore: subjects.reduce(0.0) { $0 + $1.gainedScore },
            totalPenaltyScore: subjects.reduce(0.0) { $0 + $1.penaltyScore },
            checkpointsCount: subjects.reduce(0) { $0 + $1.checkpointsCount },
            averageGrade: avgGrade,
            gradedCount: allGrades.count,
            gradeCounts: gradeCounts,
            bySubject: sortedSubjects
        )
    }

    static func extractExams(
        courses: [CourseDto],
        lessonsByTypeId: [Int64: [LessonDto]]
    ) -> [ExamItem] {
        var result: [ExamItem] = []
        for course in courses {
            let examTypes = course.lessonTypes.filter { $0.isExamOrCredit }
            for type in examTypes {
                let primary = (lessonsByTypeId[type.id] ?? []).first
                let room = primary?.room?.trimmingCharacters(in: .whitespacesAndNewlines)
                let teacher = primary?.teacher?.trimmingCharacters(in: .whitespacesAndNewlines)
                let gradeText = primary?.gradeText?.trimmingCharacters(in: .whitespacesAndNewlines)
                result.append(
                    ExamItem(
                        courseName: course.name,
                        typeName: type.name,
                        lessonTypeId: type.id,
                        currentRating: course.currentRating,
                        maxRating: course.maxRating,
                        date: primary?.date,
                        room: room?.isEmpty == false ? room : nil,
                        teacher: teacher?.isEmpty == false ? teacher : nil,
                        gradeText: gradeText?.isEmpty == false ? gradeText : nil,
                        grade: primary?.grade ?? 0,
                        gainedScore: primary?.gainedScore ?? 0.0
                    )
                )
            }
        }
        return result.sorted { a, b in
            let aEmpty = a.date?.isEmpty ?? true
            let bEmpty = b.date?.isEmpty ?? true
            if aEmpty != bEmpty { return !aEmpty }
            let ad = a.date ?? "9999"
            let bd = b.date ?? "9999"
            if ad != bd { return ad < bd }
            if a.typeName != b.typeName { return a.typeName < b.typeName }
            return a.courseName < b.courseName
        }
    }

    static func extractTeachers(days: [ScheduleDayDto]) -> [TeacherSummary] {
        var map: [String: Set<String>] = [:]
        for day in days {
            for lesson in day.lessons {
                let name = lesson.teacher?.name.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                if !name.isEmpty {
                    map[name, default: []].insert(lesson.discipline.trimmingCharacters(in: .whitespacesAndNewlines))
                }
            }
        }
        return map.map { TeacherSummary(name: $0.key, subjects: Array($0.value).sorted()) }
            .sorted { $0.name < $1.name }
    }

    private static func isPastOrMarked(_ lesson: LessonDto) -> Bool {
        if lesson.attendance != 1 { return true }
        guard let d = DateFormatUtils.parseDateOnly(lesson.date) else { return true }
        let today = Calendar.current.startOfDay(for: Date())
        return d <= today
    }

    private static func extractNumericGrade(_ lesson: LessonDto) -> Int? {
        if (2...5).contains(lesson.grade) { return lesson.grade }
        let txt = lesson.gradeText?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
        if txt == "5" || txt.contains("отлично") { return 5 }
        if txt == "4" || txt.contains("хорошо") { return 4 }
        if txt == "3" || txt.contains("удовлетв") { return 3 }
        if txt == "2" || txt.contains("неудовл") { return 2 }
        return nil
    }
}

enum DateFormatUtils {
    private static let ruLocale = Locale(identifier: "ru_RU")

    private static func makeParser(_ format: String) -> DateFormatter {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.dateFormat = format
        return df
    }

    private static func makeRuFormatter(_ format: String) -> DateFormatter {
        let df = DateFormatter()
        df.locale = ruLocale
        df.dateFormat = format
        return df
    }

    static func parseDateOnly(_ raw: String?) -> Date? {
        guard let raw, raw.count >= 10 else { return nil }
        let prefix = String(raw.prefix(10))
        return makeParser("yyyy-MM-dd").date(from: prefix)
    }

    static func parseDateTime(_ raw: String?) -> Date? {
        guard let raw, raw.count >= 19 else { return nil }
        let prefix = String(raw.prefix(19))
        return makeParser("yyyy-MM-dd'T'HH:mm:ss").date(from: prefix)
    }

    static func isSameDay(_ raw: String?, as date: Date) -> Bool {
        guard let parsed = parseDateOnly(raw) else { return false }
        return Calendar.current.isDate(parsed, inSameDayAs: date)
    }

    static func formatShortDate(_ raw: String?) -> String {
        guard let d = parseDateOnly(raw) else { return "" }
        return makeRuFormatter("d MMM").string(from: d)
    }

    static func formatFullDate(_ raw: String?) -> String {
        guard let d = parseDateOnly(raw) else { return "Дата уточняется" }
        return makeRuFormatter("dd.MM.yyyy").string(from: d)
    }

    static func formatTime(_ raw: String?) -> String {
        guard let d = parseDateTime(raw) else { return "" }
        return makeRuFormatter("HH:mm").string(from: d)
    }

    static func formatDateTime(_ date: Date) -> String {
        makeRuFormatter("dd.MM.yyyy HH:mm").string(from: date)
    }

    static func formatWeekRange(begin: String, end: String) -> String {
        guard let b = parseDateOnly(begin), let e = parseDateOnly(end) else { return "" }
        let fmt = makeRuFormatter("d MMM")
        return "\(fmt.string(from: b)) – \(fmt.string(from: e))"
    }
}
