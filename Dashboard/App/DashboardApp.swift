import SwiftUI

@main
struct DashboardApp: App {
    @State private var home = HomeStore()
    @State private var weather = WeatherStore()

    var body: some Scene {
        WindowGroup {
            DashboardView()
                .environment(home)
                .environment(weather)
                .preferredColorScheme(.dark)
        }
    }
}
