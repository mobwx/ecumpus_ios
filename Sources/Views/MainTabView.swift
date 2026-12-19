import SwiftUI

struct MainTabView: View {
    @EnvironmentObject var vm: AppViewModel
    @EnvironmentObject var theme: ThemeManager
    @Environment(\.colorScheme) var scheme

    @State private var selectedTab: AppTab = .home
    @State private var studySection: StudySection = .subjects
    @State private var showAppearance: Bool = false
    @State private var showHomeCustomize: Bool = false

    var body: some View {
        ZStack(alignment: .top) {
            TabView(selection: $selectedTab) {
                ForEach(theme.dockOrder) { tab in
                    NavigationStack {
                        tabContent(for: tab)
                            .navigationTitle(navTitle(for: tab))
                            .navigationBarTitleDisplayMode(.inline)
                            .toolbar {
                                ToolbarItemGroup(placement: .navigationBarTrailing) {
                                    if tab == .home {
                                        Button {
                                            showHomeCustomize = true
                                        } label: {
                                            Image(systemName: "slider.horizontal.3")
                                        }
                                    }
                                    if tab == .profile {
                                        Button {
                                            showAppearance = true
                                        } label: {
                                            Image(systemName: "paintpalette")
                                        }
                                    }
                                    Button {
                                        Task { await handleRefresh(for: tab) }
                                    } label: {
                                        Image(systemName: "arrow.clockwise")
                                    }
                                    .disabled(vm.isRefreshing || vm.isSyncingStats)
                                }
                            }
                    }
                    .tabItem {
                        Label(tab.title, systemImage: tab.systemImage)
                    }
                    .tag(tab)
                }
            }
            .tint(theme.accent(for: scheme))

            // Лёгкий баннер уведомлений (toast)
            if let msg = vm.toastMessage {
                Text(msg)
                    .font(.footnote.weight(.medium))
                    .foregroundColor(.primary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(.regularMaterial, in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.7))
                    .shadow(color: .black.opacity(0.14), radius: 8, y: 4)
                    .padding(.top, 56)
                    .padding(.horizontal, 20)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: vm.toastMessage)
        .sheet(isPresented: $showAppearance) {
            AppearanceSheetView()
        }
        .sheet(isPresented: $showHomeCustomize) {
            HomeCustomizeSheet()
        }
        .task {
            if let first = theme.dockOrder.first {
                selectedTab = first
            }
            await vm.loadInitialAndRefresh()
        }
        .task(id: "\(selectedTab.rawValue)-\(studySection.rawValue)-\(vm.studiesVm != nil)") {
            let needsLessons = selectedTab == .home
                || selectedTab == .stats
                || (selectedTab == .study && studySection == .exams)
            if needsLessons && vm.studiesVm != nil {
                await vm.syncAllCurrentLessons(force: false)
            }
        }
    }

    @ViewBuilder
    private func tabContent(for tab: AppTab) -> some View {
        switch tab {
        case .home:
            HomeDashboardView(
                onOpenCustomize: { showHomeCustomize = true },
                onGoToSchedule: { selectedTab = .schedule },
                onGoToStats: { selectedTab = .stats },
                onGoToExams: {
                    studySection = .exams
                    selectedTab = .study
                },
                onGoToProfile: { selectedTab = .profile }
            )
        case .schedule:
            ScheduleView()
        case .study:
            StudyHubView(section: $studySection)
        case .stats:
            StatsView()
        case .profile:
            ProfileView()
        }
    }

    private func navTitle(for tab: AppTab) -> String {
        switch tab {
        case .home: return "eCUMpus"
        case .schedule: return vm.groupName ?? "Расписание"
        case .study: return "Учёба"
        case .stats: return "Статистика"
        case .profile: return "Профиль"
        }
    }

    private func handleRefresh(for tab: AppTab) async {
        if tab == .stats || (tab == .study && studySection == .exams) {
            if !vm.currentCourses.isEmpty {
                await vm.syncAllCurrentLessons(force: true)
            } else {
                await vm.refreshCoreData()
            }
        } else {
            await vm.refreshCoreData()
        }
    }
}
