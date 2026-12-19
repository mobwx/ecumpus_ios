import Foundation
import SwiftUI
import UIKit

@MainActor
final class AppViewModel: ObservableObject {
    let client = EcampusClient()
    private let defaults = UserDefaults.standard

    @Published var isLoggedIn: Bool
    @Published var scheduleVm: ScheduleViewModel?
    @Published var studiesVm: StudiesViewModel?
    @Published var profileVm: ProfileViewModel?
    @Published var userpicPath: String?
    @Published var userpicImage: UIImage?
    @Published var lastUpdatedMillis: Int64 = 0

    @Published var selectedWeekIndex: Int = 0
    @Published var weekDaysCache: [Int: [ScheduleDayDto]] = [:]
    @Published var isLoadingWeek: Bool = false

    @Published var termCoursesCache: [Int64: [CourseDto]] = [:]
    @Published var lessonsByTypeId: [Int64: [LessonDto]] = [:]

    @Published var isRefreshing: Bool = false
    @Published var isSyncingStats: Bool = false
    @Published var syncProgress: Double = 0.0
    @Published var toastMessage: String?

    @Published var nickname: String {
        didSet { defaults.set(nickname, forKey: "local_nickname") }
    }
    @Published var homeConfig: HomeDashboardConfig {
        didSet { saveHomeConfig(homeConfig) }
    }

    init() {
        self.isLoggedIn = client.isLoggedIn()
        self.nickname = defaults.string(forKey: "local_nickname") ?? ""
        if let data = defaults.data(forKey: "home_dashboard_v1"),
           let decoded = try? JSONDecoder().decode(HomeDashboardConfig.self, from: data) {
            self.homeConfig = decoded
        } else {
            self.homeConfig = HomeDashboardConfig()
        }
    }

    var savedLogin: String { client.savedLogin() }
    var sessionExpiryDate: Date? { client.sessionExpiryDate() }

    var groupName: String? {
        let name = scheduleVm?.weekdays
            .flatMap { $0.lessons }
            .flatMap { $0.groups }
            .first?.name
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return (name?.isEmpty == false) ? name : nil
    }

    var fullLegalName: String {
        let raw = profileVm?.educationDetails.first?.fullName.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return raw.isEmpty ? "Студент СКФУ" : raw
    }

    var displayName: String {
        let nick = nickname.trimmingCharacters(in: .whitespacesAndNewlines)
        return nick.isEmpty ? fullLegalName : nick
    }

    var currentSpeciality: SpecialityDto? {
        studiesVm?.specialities.first
    }

    var currentTerm: TermDto? {
        guard let spec = currentSpeciality else { return nil }
        let terms = spec.academicYears.flatMap { $0.terms }
        return terms.first(where: { $0.isCurrent }) ?? terms.first
    }

    var currentCourses: [CourseDto] {
        currentTerm?.courses ?? []
    }

    func showToast(_ message: String) {
        toastMessage = message
        Task {
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            if toastMessage == message {
                toastMessage = nil
            }
        }
    }

    func onLoginSuccess() {
        isLoggedIn = true
        Task { await refreshCoreData() }
    }

    func logout() {
        client.logout()
        isLoggedIn = false
        scheduleVm = nil
        studiesVm = nil
        profileVm = nil
        userpicPath = nil
        userpicImage = nil
        weekDaysCache = [:]
        termCoursesCache = [:]
        lessonsByTypeId = [:]
        lastUpdatedMillis = 0
    }

    func loadInitialAndRefresh() async {
        let loaded = await Task.detached(priority: .userInitiated) { [client] in
            (client.loadCache(), client.loadCachedUserpic())
        }.value

        let cached = loaded.0
        if let pic = loaded.1 { self.userpicImage = pic }
        if let sch = cached.schedule {
            self.scheduleVm = sch
            self.selectedWeekIndex = sch.currentWeekIndex
            self.weekDaysCache[sch.currentWeekIndex] = sch.weekdays
        }
        if let stu = cached.studies { self.studiesVm = stu }
        if let pro = cached.profile { self.profileVm = pro }
        if let up = cached.userpicPath { self.userpicPath = up }
        if !cached.lessonsByTypeId.isEmpty { self.lessonsByTypeId = cached.lessonsByTypeId }
        self.lastUpdatedMillis = cached.lastUpdatedMillis

        await refreshCoreData()
    }

    func refreshCoreData() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        async let schTask: Result<(ScheduleViewModel, String?), Error> = capture { try await self.client.fetchSchedulePage() }
        async let stuTask: Result<(StudiesViewModel, String?), Error> = capture { try await self.client.fetchStudiesPage() }
        async let proTask: Result<(ProfileViewModel, String?), Error> = capture { try await self.client.fetchProfilePage() }

        let (schRes, stuRes, proRes) = await (schTask, stuTask, proTask)

        switch schRes {
        case .success(let (sch, pic)):
            scheduleVm = sch
            selectedWeekIndex = sch.currentWeekIndex
            weekDaysCache[sch.currentWeekIndex] = sch.weekdays
            if let pic { userpicPath = pic }
        case .failure(let err):
            handleError(err)
        }

        switch stuRes {
        case .success(let (stu, pic)):
            studiesVm = stu
            if let pic { userpicPath = pic }
        case .failure(let err):
            handleError(err)
        }

        switch proRes {
        case .success(let (pro, pic)):
            profileVm = pro
            if let pic { userpicPath = pic }
        case .failure(let err):
            handleError(err)
        }

        lastUpdatedMillis = Int64(Date().timeIntervalSince1970 * 1000)
        persistCache()

        if let path = userpicPath {
            if let fresh = await client.fetchUserpic(relativePath: path) {
                userpicImage = fresh
            }
        }
    }

    func selectWeek(_ index: Int) async {
        guard let vm = scheduleVm, vm.weeks.indices.contains(index) else { return }
        selectedWeekIndex = index
        if weekDaysCache[index] != nil { return }

        isLoadingWeek = true
        defer { isLoadingWeek = false }

        let week = vm.weeks[index]
        do {
            let days = try await client.fetchScheduleWeek(
                dateBegin: week.dateBegin,
                targetId: vm.model.id,
                targetType: vm.model.type
            )
            weekDaysCache[index] = days
        } catch {
            handleError(error)
        }
    }

    func loadTermCourses(studentId: Int64, termId: Int64) async {
        if termCoursesCache[termId] != nil { return }
        do {
            let courses = try await client.fetchTermCourses(studentId: studentId, termId: termId)
            termCoursesCache[termId] = courses
        } catch {
            handleError(error)
        }
    }

    func loadLessons(studentId: Int64, lessonTypeId: Int64, force: Bool = false) async {
        if !force && lessonsByTypeId[lessonTypeId] != nil { return }
        do {
            let list = try await client.fetchLessons(studentId: studentId, lessonTypeId: lessonTypeId)
            lessonsByTypeId[lessonTypeId] = list
            persistCache()
        } catch {
            handleError(error)
        }
    }

    func syncAllCurrentLessons(force: Bool = false) async {
        guard !isSyncingStats, let spec = currentSpeciality else { return }
        let courses = currentCourses
        let allTypeIds = Array(Set(courses.flatMap { $0.lessonTypes }.filter { !$0.isSelfStudy }.map { $0.id }))
        let toFetch = allTypeIds.filter { force || lessonsByTypeId[$0] == nil }
        guard !toFetch.isEmpty else { return }

        isSyncingStats = true
        syncProgress = 0.0
        defer {
            isSyncingStats = false
            syncProgress = 0.0
        }

        let total = Double(toFetch.count)
        var completed = 0
        var sessionExpired = false

        // Загружаем пачками по 6 запросов параллельно (оптимально для ecampus.ncfu.ru)
        let batchSize = 6
        var idx = 0
        while idx < toFetch.count {
            let end = min(idx + batchSize, toFetch.count)
            let batch = Array(toFetch[idx..<end])
            let results: [(Int64, Result<[LessonDto], Error>)] = await withTaskGroup(
                of: (Int64, Result<[LessonDto], Error>).self
            ) { group in
                for typeId in batch {
                    group.addTask { [client] in
                        do {
                            let lessons = try await client.fetchLessons(studentId: spec.id, lessonTypeId: typeId)
                            return (typeId, .success(lessons))
                        } catch {
                            return (typeId, .failure(error))
                        }
                    }
                }
                var collected: [(Int64, Result<[LessonDto], Error>)] = []
                for await item in group {
                    collected.append(item)
                }
                return collected
            }

            for (typeId, res) in results {
                completed += 1
                syncProgress = Double(completed) / total
                switch res {
                case .success(let list):
                    lessonsByTypeId[typeId] = list
                case .failure(let err):
                    if case EcampusError.sessionExpired = err {
                        sessionExpired = true
                    }
                }
            }

            if sessionExpired {
                logout()
                return
            }
            idx = end
        }

        lastUpdatedMillis = Int64(Date().timeIntervalSince1970 * 1000)
        persistCache()
    }

    private func persistCache() {
        let snapshot = CachedPortalData(
            schedule: scheduleVm,
            studies: studiesVm,
            profile: profileVm,
            userpicPath: userpicPath,
            lessonsByTypeId: lessonsByTypeId,
            lastUpdatedMillis: lastUpdatedMillis
        )
        Task.detached(priority: .utility) { [client] in
            client.saveCache(snapshot)
        }
    }

    private func saveHomeConfig(_ cfg: HomeDashboardConfig) {
        if let data = try? JSONEncoder().encode(cfg) {
            defaults.set(data, forKey: "home_dashboard_v1")
        }
    }

    private func handleError(_ error: Error) {
        if case EcampusError.sessionExpired = error {
            logout()
        } else {
            showToast(error.localizedDescription)
        }
    }

    private func capture<T>(_ work: () async throws -> T) async -> Result<T, Error> {
        do {
            return .success(try await work())
        } catch {
            return .failure(error)
        }
    }
}
