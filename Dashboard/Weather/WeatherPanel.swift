import SwiftUI
import WeatherKit

struct WeatherPanel: View {
    @Environment(WeatherStore.self) private var weather
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let current = weather.current {
                currentView(current)
                hourlyView
                dailyView
            } else if weather.locationDenied {
                Label("Standortzugriff erlauben, um das Wetter zu sehen (Einstellungen › Dashboard).",
                      systemImage: "location.slash")
                    .foregroundStyle(.secondary)
            } else if let error = weather.errorText {
                Label(error, systemImage: "cloud.slash").foregroundStyle(.secondary)
            } else {
                ProgressView("Wetter wird geladen …")
            }
            attributionView
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func currentView(_ current: CurrentWeather) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if let place = weather.placeName {
                Text(place).font(.headline).foregroundStyle(.secondary)
            }
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Image(systemName: current.symbolName).symbolVariant(.fill)
                    .symbolRenderingMode(.multicolor)
                    .font(.system(size: 44))
                Text(current.temperature.formatted(.measurement(width: .narrow, usage: .weather,
                                                                numberFormatStyle: .number.precision(.fractionLength(0)))))
                    .font(.system(size: 56, weight: .light, design: .rounded))
            }
            Text(current.condition.description).font(.title3)
            if let today = weather.daily.first {
                Text("H: \(short(today.highTemperature))  T: \(short(today.lowTemperature))")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var hourlyView: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 16) {
                ForEach(weather.hourly, id: \.date) { hour in
                    VStack(spacing: 6) {
                        Text(hour.date, format: .dateTime.hour()).font(.caption).foregroundStyle(.secondary)
                        Image(systemName: hour.symbolName).symbolVariant(.fill).symbolRenderingMode(.multicolor)
                        Text(short(hour.temperature)).font(.callout).monospacedDigit()
                    }
                }
            }
        }
    }

    private var dailyView: some View {
        VStack(spacing: 8) {
            ForEach(weather.daily, id: \.date) { day in
                HStack {
                    Text(day.date, format: .dateTime.weekday(.abbreviated))
                        .frame(width: 44, alignment: .leading)
                    Image(systemName: day.symbolName).symbolVariant(.fill).symbolRenderingMode(.multicolor)
                        .frame(width: 30)
                    if day.precipitationChance >= 0.2 {
                        Text(day.precipitationChance, format: .percent.precision(.fractionLength(0)))
                            .font(.caption).foregroundStyle(.cyan)
                    }
                    Spacer()
                    Text(short(day.lowTemperature)).foregroundStyle(.secondary).monospacedDigit()
                    Text(short(day.highTemperature)).monospacedDigit()
                }
            }
        }
    }

    /// Von Apple vorgeschriebene Quellenangabe für WeatherKit-Daten.
    @ViewBuilder private var attributionView: some View {
        if let attribution = weather.attribution {
            Link(destination: attribution.legalPageURL) {
                AsyncImage(url: colorScheme == .dark ? attribution.combinedMarkDarkURL : attribution.combinedMarkLightURL) { image in
                    image.resizable().scaledToFit()
                } placeholder: {
                    Text(" Weather").font(.caption)
                }
                .frame(height: 12)
            }
        }
    }

    private func short(_ value: Measurement<UnitTemperature>) -> String {
        value.formatted(.measurement(width: .narrow, usage: .weather, numberFormatStyle: .number.precision(.fractionLength(0))))
    }
}
