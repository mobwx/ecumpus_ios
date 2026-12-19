import Foundation

struct ScheduleViewModel: Codable, Hashable, Sendable {
    let currentWeekIndex: Int
    let weekdays: [ScheduleDayDto]
    let weeks: [ScheduleWeekDto]
    let model: ScheduleHeaderModel

    enum CodingKeys: String, CodingKey {
        case currentWeekIndex
        case weekdays
        case weeks
        case model = "Model"
    }

    init(
        currentWeekIndex: Int = 0,
        weekdays: [ScheduleDayDto] = [],
        weeks: [ScheduleWeekDto] = [],
        model: ScheduleHeaderModel = ScheduleHeaderModel()
    ) {
        self.currentWeekIndex = currentWeekIndex
        self.weekdays = weekdays
        self.weeks = weeks
        self.model = model
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.currentWeekIndex = (try? c.decodeIfPresent(Int.self, forKey: .currentWeekIndex)) ?? 0
        self.weekdays = (try? c.decodeIfPresent([ScheduleDayDto].self, forKey: .weekdays)) ?? []
        self.weeks = (try? c.decodeIfPresent([ScheduleWeekDto].self, forKey: .weeks)) ?? []
        self.model = (try? c.decodeIfPresent(ScheduleHeaderModel.self, forKey: .model)) ?? ScheduleHeaderModel()
    }
}

struct ScheduleHeaderModel: Codable, Hashable, Sendable {
    let id: Int64
    let type: Int
    let scheduleExist: Bool
    let personalSchedule: Bool
    let title: String

    enum CodingKeys: String, CodingKey {
        case id = "Id"
        case type = "Type"
        case scheduleExist = "ScheduleExist"
        case personalSchedule = "PersonalSchedule"
        case title = "Title"
    }

    init(id: Int64 = 0, type: Int = 4, scheduleExist: Bool = true, personalSchedule: Bool = true, title: String = "") {
        self.id = id
        self.type = type
        self.scheduleExist = scheduleExist
        self.personalSchedule = personalSchedule
        self.title = title
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = (try? c.decodeIfPresent(Int64.self, forKey: .id)) ?? 0
        self.type = (try? c.decodeIfPresent(Int.self, forKey: .type)) ?? 4
        self.scheduleExist = (try? c.decodeIfPresent(Bool.self, forKey: .scheduleExist)) ?? true
        self.personalSchedule = (try? c.decodeIfPresent(Bool.self, forKey: .personalSchedule)) ?? true
        self.title = (try? c.decodeIfPresent(String.self, forKey: .title)) ?? ""
    }
}

struct ScheduleWeekDto: Codable, Hashable, Sendable {
    let dateBegin: String
    let dateEnd: String
    let number: Int

    enum CodingKeys: String, CodingKey {
        case dateBegin = "DateBegin"
        case dateEnd = "DateEnd"
        case number = "Number"
    }

    init(dateBegin: String = "", dateEnd: String = "", number: Int = 1) {
        self.dateBegin = dateBegin
        self.dateEnd = dateEnd
        self.number = number
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.dateBegin = (try? c.decodeIfPresent(String.self, forKey: .dateBegin)) ?? ""
        self.dateEnd = (try? c.decodeIfPresent(String.self, forKey: .dateEnd)) ?? ""
        self.number = (try? c.decodeIfPresent(Int.self, forKey: .number)) ?? 1
    }
}

struct ScheduleDayDto: Codable, Hashable, Identifiable, Sendable {
    let id: Int
    let weekDay: String
    let date: String
    let lessons: [ScheduleLessonDto]

    enum CodingKeys: String, CodingKey {
        case id = "Id"
        case weekDay = "WeekDay"
        case date = "Date"
        case lessons = "Lessons"
    }

    init(id: Int = 0, weekDay: String = "", date: String = "", lessons: [ScheduleLessonDto] = []) {
        self.id = id
        self.weekDay = weekDay
        self.date = date
        self.lessons = lessons
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = (try? c.decodeIfPresent(Int.self, forKey: .id)) ?? 0
        self.weekDay = (try? c.decodeIfPresent(String.self, forKey: .weekDay)) ?? ""
        self.date = (try? c.decodeIfPresent(String.self, forKey: .date)) ?? ""
        self.lessons = (try? c.decodeIfPresent([ScheduleLessonDto].self, forKey: .lessons)) ?? []
    }
}

struct ScheduleLessonDto: Codable, Hashable, Identifiable, Sendable {
    let id: Int64
    let discipline: String
    let timeBegin: String
    let timeEnd: String
    let aud: NamedIdDto?
    let lessonType: String
    let pairNumberStart: Int
    let pairNumberEnd: Int
    let teacher: NamedIdDto?
    let groups: [ScheduleGroupDto]
    let current: Bool
    let lessonName: String

    enum CodingKeys: String, CodingKey {
        case id = "Id"
        case discipline = "Discipline"
        case timeBegin = "TimeBegin"
        case timeEnd = "TimeEnd"
        case aud = "Aud"
        case lessonType = "LessonType"
        case pairNumberStart = "PairNumberStart"
        case pairNumberEnd = "PairNumberEnd"
        case teacher = "Teacher"
        case groups = "Groups"
        case current = "Current"
        case lessonName = "LessonName"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = (try? c.decodeIfPresent(Int64.self, forKey: .id)) ?? 0
        self.discipline = (try? c.decodeIfPresent(String.self, forKey: .discipline)) ?? ""
        self.timeBegin = (try? c.decodeIfPresent(String.self, forKey: .timeBegin)) ?? ""
        self.timeEnd = (try? c.decodeIfPresent(String.self, forKey: .timeEnd)) ?? ""
        self.aud = try? c.decodeIfPresent(NamedIdDto.self, forKey: .aud)
        self.lessonType = (try? c.decodeIfPresent(String.self, forKey: .lessonType)) ?? ""
        self.pairNumberStart = (try? c.decodeIfPresent(Int.self, forKey: .pairNumberStart)) ?? 0
        self.pairNumberEnd = (try? c.decodeIfPresent(Int.self, forKey: .pairNumberEnd)) ?? 0
        self.teacher = try? c.decodeIfPresent(NamedIdDto.self, forKey: .teacher)
        self.groups = (try? c.decodeIfPresent([ScheduleGroupDto].self, forKey: .groups)) ?? []
        self.current = (try? c.decodeIfPresent(Bool.self, forKey: .current)) ?? false
        self.lessonName = (try? c.decodeIfPresent(String.self, forKey: .lessonName)) ?? "пара"
    }
}

struct NamedIdDto: Codable, Hashable, Sendable {
    let id: Int64
    let name: String

    enum CodingKeys: String, CodingKey {
        case id = "Id"
        case name = "Name"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = (try? c.decodeIfPresent(Int64.self, forKey: .id)) ?? 0
        self.name = (try? c.decodeIfPresent(String.self, forKey: .name)) ?? ""
    }
}

struct ScheduleGroupDto: Codable, Hashable, Sendable {
    let id: Int64
    let name: String
    let subgroup: String

    enum CodingKeys: String, CodingKey {
        case id = "Id"
        case name = "Name"
        case subgroup = "Subgroup"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = (try? c.decodeIfPresent(Int64.self, forKey: .id)) ?? 0
        self.name = (try? c.decodeIfPresent(String.self, forKey: .name)) ?? ""
        self.subgroup = (try? c.decodeIfPresent(String.self, forKey: .subgroup)) ?? ""
    }
}

struct StudiesViewModel: Codable, Hashable, Sendable {
    let specialities: [SpecialityDto]
    let kodCart: Int64

    enum CodingKeys: String, CodingKey {
        case specialities
        case kodCart = "Kod_cart"
    }

    init(specialities: [SpecialityDto] = [], kodCart: Int64 = 0) {
        self.specialities = specialities
        self.kodCart = kodCart
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.specialities = (try? c.decodeIfPresent([SpecialityDto].self, forKey: .specialities)) ?? []
        self.kodCart = (try? c.decodeIfPresent(Int64.self, forKey: .kodCart)) ?? 0
    }
}

struct SpecialityDto: Codable, Hashable, Identifiable, Sendable {
    let id: Int64
    let name: String
    let academicYears: [AcademicYearDto]

    enum CodingKeys: String, CodingKey {
        case id = "Id"
        case name = "Name"
        case academicYears = "AcademicYears"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = (try? c.decodeIfPresent(Int64.self, forKey: .id)) ?? 0
        self.name = (try? c.decodeIfPresent(String.self, forKey: .name)) ?? ""
        self.academicYears = (try? c.decodeIfPresent([AcademicYearDto].self, forKey: .academicYears)) ?? []
    }
}

struct AcademicYearDto: Codable, Hashable, Identifiable, Sendable {
    let id: Int64
    let name: String
    let kursTypeName: String
    let terms: [TermDto]

    enum CodingKeys: String, CodingKey {
        case id = "Id"
        case name = "Name"
        case kursTypeName = "KursTypeName"
        case terms = "Terms"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = (try? c.decodeIfPresent(Int64.self, forKey: .id)) ?? 0
        self.name = (try? c.decodeIfPresent(String.self, forKey: .name)) ?? ""
        self.kursTypeName = (try? c.decodeIfPresent(String.self, forKey: .kursTypeName)) ?? "курс"
        self.terms = (try? c.decodeIfPresent([TermDto].self, forKey: .terms)) ?? []
    }
}

struct TermDto: Codable, Hashable, Identifiable, Sendable {
    let id: Int64
    let name: String
    let termTypeName: String
    let isCurrent: Bool
    let courses: [CourseDto]?

    enum CodingKeys: String, CodingKey {
        case id = "Id"
        case name = "Name"
        case termTypeName = "TermTypeName"
        case isCurrent = "IsCurrent"
        case courses = "Courses"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = (try? c.decodeIfPresent(Int64.self, forKey: .id)) ?? 0
        self.name = (try? c.decodeIfPresent(String.self, forKey: .name)) ?? ""
        self.termTypeName = (try? c.decodeIfPresent(String.self, forKey: .termTypeName)) ?? "семестр"
        self.isCurrent = (try? c.decodeIfPresent(Bool.self, forKey: .isCurrent)) ?? false
        self.courses = try? c.decodeIfPresent([CourseDto].self, forKey: .courses)
    }
}

struct CourseDto: Codable, Hashable, Identifiable, Sendable {
    let id: Int64
    let name: String
    let currentRating: Double
    let maxRating: Double
    let averageRating: Double
    let averageBonus: Double
    let termsForAtt: String?
    let lessonTypes: [LessonTypeDto]

    enum CodingKeys: String, CodingKey {
        case id = "Id"
        case name = "Name"
        case currentRating = "CurrentRating"
        case maxRating = "MaxRating"
        case averageRating
        case averageBonus
        case termsForAtt
        case lessonTypes = "LessonTypes"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = (try? c.decodeIfPresent(Int64.self, forKey: .id)) ?? 0
        self.name = (try? c.decodeIfPresent(String.self, forKey: .name)) ?? ""
        self.currentRating = (try? c.decodeIfPresent(Double.self, forKey: .currentRating)) ?? 0.0
        self.maxRating = (try? c.decodeIfPresent(Double.self, forKey: .maxRating)) ?? 0.0
        self.averageRating = (try? c.decodeIfPresent(Double.self, forKey: .averageRating)) ?? 0.0
        self.averageBonus = (try? c.decodeIfPresent(Double.self, forKey: .averageBonus)) ?? 0.0
        self.termsForAtt = try? c.decodeIfPresent(String.self, forKey: .termsForAtt)
        self.lessonTypes = (try? c.decodeIfPresent([LessonTypeDto].self, forKey: .lessonTypes)) ?? []
    }
}

struct LessonTypeDto: Codable, Hashable, Identifiable, Sendable {
    let id: Int64
    let parentId: Int64
    let kodPr: Int64
    let lessonType: Int
    let name: String

    enum CodingKeys: String, CodingKey {
        case id = "Id"
        case parentId = "ParentId"
        case kodPr = "Kod_pr"
        case lessonType = "LessonType"
        case name = "Name"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = (try? c.decodeIfPresent(Int64.self, forKey: .id)) ?? 0
        self.parentId = (try? c.decodeIfPresent(Int64.self, forKey: .parentId)) ?? 0
        self.kodPr = (try? c.decodeIfPresent(Int64.self, forKey: .kodPr)) ?? 0
        self.lessonType = (try? c.decodeIfPresent(Int.self, forKey: .lessonType)) ?? 0
        self.name = (try? c.decodeIfPresent(String.self, forKey: .name)) ?? ""
    }

    var isExamOrCredit: Bool {
        let lower = name.lowercased()
        return [4, 5, 55].contains(lessonType)
            || lower.contains("экзамен")
            || lower.contains("зачет")
            || lower.contains("зачёт")
            || lower.contains("курсов")
    }

    var isSelfStudy: Bool {
        lessonType == 23 || name.lowercased().contains("самостоятельная")
    }
}

struct LessonDto: Codable, Hashable, Identifiable, Sendable {
    let id: Int64
    let loadId: Int64?
    let kodPr: Int64
    let name: String?
    let shortName: String?
    let date: String?
    let room: String?
    let teacher: String?
    let theme: String?
    let homeWork: String?
    let isCheckpoint: Bool
    let hasFile: Bool
    let attendance: Int
    let grade: Int
    let gradeText: String?
    let gainedScore: Double
    let lostScore: Double
    let penaltyScore: Double

    enum CodingKeys: String, CodingKey {
        case id = "Id"
        case loadId = "LoadId"
        case kodPr = "Kod_pr"
        case name = "Name"
        case shortName = "ShortName"
        case date = "Date"
        case room = "Room"
        case teacher = "Teacher"
        case theme = "Theme"
        case homeWork = "HomeWork"
        case isCheckpoint = "IsCheckpoint"
        case hasFile = "HasFile"
        case attendance = "Attendance"
        case grade = "Grade"
        case gradeText = "GradeText"
        case gainedScore = "GainedScore"
        case lostScore = "LostScore"
        case penaltyScore = "PenaltyScore"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = (try? c.decodeIfPresent(Int64.self, forKey: .id)) ?? 0
        self.loadId = try? c.decodeIfPresent(Int64.self, forKey: .loadId)
        self.kodPr = (try? c.decodeIfPresent(Int64.self, forKey: .kodPr)) ?? 0
        self.name = try? c.decodeIfPresent(String.self, forKey: .name)
        self.shortName = try? c.decodeIfPresent(String.self, forKey: .shortName)
        self.date = try? c.decodeIfPresent(String.self, forKey: .date)
        self.room = try? c.decodeIfPresent(String.self, forKey: .room)
        self.teacher = try? c.decodeIfPresent(String.self, forKey: .teacher)
        self.theme = try? c.decodeIfPresent(String.self, forKey: .theme)
        self.homeWork = try? c.decodeIfPresent(String.self, forKey: .homeWork)
        self.isCheckpoint = (try? c.decodeIfPresent(Bool.self, forKey: .isCheckpoint)) ?? false
        self.hasFile = (try? c.decodeIfPresent(Bool.self, forKey: .hasFile)) ?? false
        self.attendance = (try? c.decodeIfPresent(Int.self, forKey: .attendance)) ?? 1
        self.grade = (try? c.decodeIfPresent(Int.self, forKey: .grade)) ?? 0
        self.gradeText = try? c.decodeIfPresent(String.self, forKey: .gradeText)
        self.gainedScore = (try? c.decodeIfPresent(Double.self, forKey: .gainedScore)) ?? 0.0
        self.lostScore = (try? c.decodeIfPresent(Double.self, forKey: .lostScore)) ?? 0.0
        self.penaltyScore = (try? c.decodeIfPresent(Double.self, forKey: .penaltyScore)) ?? 0.0
    }
}

struct ProfileViewModel: Codable, Hashable, Sendable {
    let educationDetails: [EducationDetailDto]

    enum CodingKeys: String, CodingKey {
        case educationDetails = "EducationDetails"
    }

    init(educationDetails: [EducationDetailDto] = []) {
        self.educationDetails = educationDetails
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.educationDetails = (try? c.decodeIfPresent([EducationDetailDto].self, forKey: .educationDetails)) ?? []
    }
}

struct EducationDetailDto: Codable, Hashable, Sendable {
    let kodCont: Int64
    let fullName: String
    let entranceYear: Int
    let course: Int
    let specialty: String
    let specialtyName: String
    let studyForm: String
    let studyPeriod: Double
    let educationLevel: String
    let institute: String?
    let department: String?

    enum CodingKeys: String, CodingKey {
        case kodCont = "KodCont"
        case fullName = "FullName"
        case entranceYear = "EntranceYear"
        case course = "Course"
        case specialty = "Specialty"
        case specialtyName = "SpecialtyName"
        case studyForm = "StudyForm"
        case studyPeriod = "StudyPeriod"
        case educationLevel = "EducationLevel"
        case institute = "Institute"
        case department = "Department"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.kodCont = (try? c.decodeIfPresent(Int64.self, forKey: .kodCont)) ?? 0
        self.fullName = (try? c.decodeIfPresent(String.self, forKey: .fullName)) ?? ""
        self.entranceYear = (try? c.decodeIfPresent(Int.self, forKey: .entranceYear)) ?? 0
        self.course = (try? c.decodeIfPresent(Int.self, forKey: .course)) ?? 0
        self.specialty = (try? c.decodeIfPresent(String.self, forKey: .specialty)) ?? ""
        self.specialtyName = (try? c.decodeIfPresent(String.self, forKey: .specialtyName)) ?? ""
        self.studyForm = (try? c.decodeIfPresent(String.self, forKey: .studyForm)) ?? ""
        self.studyPeriod = (try? c.decodeIfPresent(Double.self, forKey: .studyPeriod)) ?? 0.0
        self.educationLevel = (try? c.decodeIfPresent(String.self, forKey: .educationLevel)) ?? ""
        self.institute = try? c.decodeIfPresent(String.self, forKey: .institute)
        self.department = try? c.decodeIfPresent(String.self, forKey: .department)
    }
}

struct CachedPortalData: Codable, Sendable {
    var schedule: ScheduleViewModel?
    var studies: StudiesViewModel?
    var profile: ProfileViewModel?
    var userpicPath: String?
    var lessonsByTypeId: [Int64: [LessonDto]]
    var lastUpdatedMillis: Int64

    init(
        schedule: ScheduleViewModel? = nil,
        studies: StudiesViewModel? = nil,
        profile: ProfileViewModel? = nil,
        userpicPath: String? = nil,
        lessonsByTypeId: [Int64: [LessonDto]] = [:],
        lastUpdatedMillis: Int64 = 0
    ) {
        self.schedule = schedule
        self.studies = studies
        self.profile = profile
        self.userpicPath = userpicPath
        self.lessonsByTypeId = lessonsByTypeId
        self.lastUpdatedMillis = lastUpdatedMillis
    }
}

struct HomeDashboardConfig: Codable, Equatable, Sendable {
    var showProfileCard: Bool = true
    var showTodaySchedule: Bool = true
    var showAttendance: Bool = true
    var showAverageGrade: Bool = true
    var showNextExam: Bool = true
}
