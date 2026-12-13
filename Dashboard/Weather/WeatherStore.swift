import Foundation
import CoreLocation
import WeatherKit
import Observation

/// Holt das Wetter für den aktuellen Standort über WeatherKit (alle 15 Minuten).
@MainActor
@Observable
final class WeatherStore: NSObject {
    private(set) var current: CurrentWeather?
    private(set) var hourly: [HourWeather] = []
    private(set) var daily: [DayWeather] = []
    private(set) var placeName: String?
    private(set) var attribution: WeatherAttribution?
    private(set) var errorText: String?
    private(set) var locationDenied = false

    @ObservationIgnored private let locationManager = CLLocationManager()
    @ObservationIgnored private var location: CLLocation?
    @ObservationIgnored private var lastFetch: Date?
    @ObservationIgnored private var timer: Timer?

    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyKilometer
        locationManager.requestWhenInUseAuthorization()
        locationManager.requestLocation()
        timer = Timer.scheduledTimer(withTimeInterval: 15 * 60, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.refresh(force: true) }
        }
    }

    func refresh(force: Bool = false) async {
        guard let location else {
            locationManager.requestLocation()
            return
        }
        if !force, let lastFetch, Date().timeIntervalSince(lastFetch) < 10 * 60 { return }
        do {
            let (cur, hours, days) = try await WeatherService.shared.weather(
                for: location, including: .current, .hourly, .daily)
            current = cur
            hourly = Array(hours.filter { $0.date > .now.addingTimeInterval(-3600) }.prefix(12))
            daily = Array(days.prefix(7))
            lastFetch = .now
            errorText = nil
            if attribution == nil { attribution = try? await WeatherService.shared.attribution }
        } catch {
            errorText = "Wetter nicht verfügbar: \(error.localizedDescription)"
        }
    }

    private func updatePlaceName(for location: CLLocation) {
        CLGeocoder().reverseGeocodeLocation(location) { [weak self] placemarks, _ in
            let name = placemarks?.first?.locality
            Task { @MainActor in self?.placeName = name }
        }
    }
}

extension WeatherStore: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            self.locationDenied = (status == .denied || status == .restricted)
            if status == .authorizedWhenInUse || status == .authorizedAlways {
                manager.requestLocation()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last else { return }
        Task { @MainActor in
            let moved = self.location.map { $0.distance(from: latest) > 2000 } ?? true
            self.location = latest
            if moved {
                self.updatePlaceName(for: latest)
                await self.refresh(force: true)
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            if self.location == nil { self.errorText = "Standort nicht verfügbar." }
        }
    }
}
