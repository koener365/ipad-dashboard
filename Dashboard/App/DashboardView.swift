import SwiftUI

struct DashboardView: View {
    @Environment(HomeStore.self) private var home
    @Environment(WeatherStore.self) private var weather
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("dashboardMode") private var dashboardMode = true

    var body: some View {
        NavigationStack {
            HStack(alignment: .top, spacing: 20) {
                VStack(spacing: 20) {
                    ClockView()
                    WeatherPanel()
                    Spacer(minLength: 0)
                }
                .frame(width: 340)

                HomePanel()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(20)
            .background(Color.black.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Toggle(isOn: $dashboardMode) {
                        Label("Dashboard-Modus", systemImage: dashboardMode ? "sun.max.fill" : "moon.zzz")
                    }
                    .toggleStyle(.button)
                    .help("Hält den Bildschirm dauerhaft an")
                }
            }
            .toolbarBackground(.hidden, for: .navigationBar)
        }
        .onAppear(perform: applyIdleTimer)
        .onChange(of: dashboardMode) { applyIdleTimer() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                applyIdleTimer()
                Task { await weather.refresh() }
            }
        }
    }

    /// Dashboard-Modus: verhindert die automatische Sperre, solange die App im Vordergrund ist.
    private func applyIdleTimer() {
        UIApplication.shared.isIdleTimerDisabled = dashboardMode
    }
}

struct ClockView: View {
    var body: some View {
        TimelineView(.everyMinute) { context in
            VStack(alignment: .leading, spacing: 4) {
                Text(context.date, format: .dateTime.hour().minute())
                    .font(.system(size: 72, weight: .thin, design: .rounded))
                    .monospacedDigit()
                Text(context.date, format: .dateTime.weekday(.wide).day().month(.wide))
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
