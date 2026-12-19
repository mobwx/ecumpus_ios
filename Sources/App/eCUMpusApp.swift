import SwiftUI

@main
struct eCUMpusApp: App {
    @StateObject private var vm = AppViewModel()
    @StateObject private var theme = ThemeManager()

    var body: some Scene {
        WindowGroup {
            Group {
                if vm.isLoggedIn {
                    MainTabView()
                } else {
                    LoginView()
                }
            }
            .environmentObject(vm)
            .environmentObject(theme)
            .preferredColorScheme(theme.mode.colorScheme)
        }
    }
}
