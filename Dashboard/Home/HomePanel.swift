import SwiftUI
import HomeKit

struct HomePanel: View {
    @Environment(HomeStore.self) private var home

    private let columns = [GridItem(.adaptive(minimum: 170, maximum: 240), spacing: 14)]

    var body: some View {
        // Lesen von `revision` sorgt dafür, dass die Ansicht bei HomeKit-Änderungen neu gezeichnet wird.
        let _ = home.revision

        Group {
            if home.authorizationDenied {
                ContentUnavailableView("Kein Zugriff auf Home",
                    systemImage: "house.slash",
                    description: Text("Erlaube den Zugriff unter Einstellungen › Datenschutz › HomeKit."))
            } else if !home.isReady {
                ProgressView("Zuhause wird geladen …")
            } else if home.home == nil {
                ContentUnavailableView("Kein Zuhause gefunden", systemImage: "house",
                    description: Text("Richte zuerst ein Zuhause in der Home-App ein."))
            } else {
                content
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header
                if !home.scenes.isEmpty { scenes }
                ForEach(home.rooms, id: \.room.uniqueIdentifier) { entry in
                    VStack(alignment: .leading, spacing: 10) {
                        Text(entry.room.name).font(.title3.bold())
                        LazyVGrid(columns: columns, spacing: 14) {
                            ForEach(entry.tiles) { tile in
                                DeviceTileView(tile: tile)
                            }
                        }
                    }
                }
            }
            .padding(.bottom, 20)
        }
        .refreshable { home.reloadValues() }
    }

    private var header: some View {
        HStack {
            if home.homes.count > 1 {
                Picker("Zuhause", selection: Binding(
                    get: { home.home?.uniqueIdentifier },
                    set: { home.selectedHomeID = $0; home.reloadValues() })) {
                    ForEach(home.homes, id: \.uniqueIdentifier) { Text($0.name).tag(Optional($0.uniqueIdentifier)) }
                }
                .pickerStyle(.menu)
            } else {
                Text(home.home?.name ?? "").font(.largeTitle.bold())
            }
            Spacer()
            if let error = home.lastError {
                Label(error, systemImage: "exclamationmark.triangle")
                    .font(.footnote).foregroundStyle(.orange).lineLimit(1)
            }
        }
    }

    private var scenes: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(home.scenes, id: \.uniqueIdentifier) { scene in
                    Button { home.run(scene) } label: {
                        Label(scene.name, systemImage: "sparkles")
                            .padding(.horizontal, 16).padding(.vertical, 12)
                            .background(.white.opacity(0.1), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

struct DeviceTileView: View {
    @Environment(HomeStore.self) private var home
    let tile: DeviceTile

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: tile.symbol)
                    .font(.title2)
                    .foregroundStyle(iconColor)
                Spacer()
                if !tile.isReachable {
                    Image(systemName: "wifi.exclamationmark").foregroundStyle(.secondary)
                }
            }
            Text(tile.name).font(.headline).lineLimit(2)
            detail
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 130, alignment: .topLeading)
        .background(background, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 18))
        .onTapGesture { if tile.power != nil { home.toggle(tile) } }
        .opacity(tile.isReachable ? 1 : 0.5)
        .animation(.easeInOut(duration: 0.2), value: tile.isOn)
    }

    @ViewBuilder private var detail: some View {
        switch tile.kind {
        case .light:
            if tile.isOn, let value = tile.brightnessValue {
                BrightnessSlider(value: value) { home.setBrightness($0, for: tile) }
            } else {
                Text(tile.isOn ? "Ein" : "Aus").foregroundStyle(.secondary)
            }
        case .outlet, .switch:
            Text(tile.isOn ? "Ein" : "Aus").foregroundStyle(.secondary)
        case .sensor:
            readings
        case .thermostat:
            readings
            if let target = tile.targetValue {
                HStack {
                    Button { home.setTarget(target - tile.targetStep, for: tile) } label: {
                        Image(systemName: "minus.circle.fill")
                    }
                    Text("Soll \(tile.targetText ?? "")").monospacedDigit()
                    Button { home.setTarget(target + tile.targetStep, for: tile) } label: {
                        Image(systemName: "plus.circle.fill")
                    }
                }
                .font(.title3)
                .buttonStyle(.plain)
            }
        }
    }

    private var readings: some View {
        HStack(spacing: 12) {
            if let t = tile.temperatureText { Text(t).font(.title2.weight(.medium)).monospacedDigit() }
            if let h = tile.humidityText {
                Label(h, systemImage: "humidity").foregroundStyle(.secondary).monospacedDigit()
            }
        }
    }

    private var iconColor: Color {
        switch tile.kind {
        case .light: tile.isOn ? .yellow : .secondary
        case .outlet, .switch: tile.isOn ? .green : .secondary
        case .sensor: .cyan
        case .thermostat: tile.isHeating ? .orange : .secondary
        }
    }

    private var background: some ShapeStyle {
        tile.isOn ? AnyShapeStyle(Color.white.opacity(0.22)) : AnyShapeStyle(Color.white.opacity(0.08))
    }
}

/// Schickt die Helligkeit erst beim Loslassen an das Gerät, statt bei jeder Bewegung.
struct BrightnessSlider: View {
    let value: Int
    let commit: (Int) -> Void
    @State private var draft: Double?

    var body: some View {
        Slider(value: Binding(get: { draft ?? Double(value) }, set: { draft = $0 }),
               in: 1...100, step: 1) { editing in
            if !editing, let draft {
                commit(Int(draft))
                self.draft = nil
            }
        }
        .tint(.yellow)
    }
}
