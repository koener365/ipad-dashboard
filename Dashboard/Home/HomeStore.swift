import Foundation
import HomeKit
import Observation

/// Kapselt HomeKit: lädt das Zuhause, hält Werte aktuell und schaltet Geräte.
/// HomeKit funktioniert nur, solange die App im Vordergrund ist.
@MainActor
@Observable
final class HomeStore: NSObject {
    private(set) var homes: [HMHome] = []
    private(set) var isReady = false
    private(set) var lastError: String?
    /// Wird bei jeder HomeKit-Änderung erhöht, damit SwiftUI neu zeichnet.
    private(set) var revision = 0

    var selectedHomeID: UUID? {
        didSet { if let id = selectedHomeID { UserDefaults.standard.set(id.uuidString, forKey: "selectedHome") } }
    }

    @ObservationIgnored private let manager = HMHomeManager()

    override init() {
        super.init()
        manager.delegate = self
    }

    var authorizationDenied: Bool {
        manager.authorizationStatus.contains(.determined) && !manager.authorizationStatus.contains(.authorized)
    }

    var home: HMHome? {
        homes.first { $0.uniqueIdentifier == selectedHomeID } ?? homes.first
    }

    /// Räume mit mindestens einem anzeigbaren Gerät; Geräte ohne Raum landen in „Standardraum“.
    var rooms: [(room: HMRoom, tiles: [DeviceTile])] {
        guard let home else { return [] }
        let allRooms = [home.roomForEntireHome()] + home.rooms
        return allRooms.compactMap { room in
            let tiles = room.accessories
                .compactMap(DeviceTile.init(accessory:))
                .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            return tiles.isEmpty ? nil : (room, tiles)
        }
    }

    var scenes: [HMActionSet] {
        (home?.actionSets ?? []).sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    // MARK: - Aktionen

    func toggle(_ tile: DeviceTile) {
        guard let power = tile.power else { return }
        let newValue = !tile.isOn
        write(newValue, to: power)
    }

    func setBrightness(_ value: Int, for tile: DeviceTile) {
        guard let brightness = tile.brightness else { return }
        write(value, to: brightness)
    }

    func setTarget(_ celsius: Double, for tile: DeviceTile) {
        guard let target = tile.targetTemperature else { return }
        let range = tile.targetRange
        write(min(max(celsius, range.lowerBound), range.upperBound), to: target)
    }

    func run(_ scene: HMActionSet) {
        home?.executeActionSet(scene) { [weak self] error in
            Task { @MainActor in
                self?.report(error)
                self?.reloadValues()
            }
        }
    }

    private func write(_ value: Any, to characteristic: HMCharacteristic) {
        characteristic.writeValue(value) { [weak self] error in
            Task { @MainActor in
                self?.report(error)
                self?.revision += 1
            }
        }
    }

    private func report(_ error: Error?) {
        lastError = error?.localizedDescription
    }

    // MARK: - Laden und Live-Updates

    private func reload() {
        homes = manager.homes
        if selectedHomeID == nil {
            let saved = UserDefaults.standard.string(forKey: "selectedHome").flatMap(UUID.init(uuidString:))
            selectedHomeID = homes.first { $0.uniqueIdentifier == saved }?.uniqueIdentifier
                ?? homes.first?.uniqueIdentifier
        }
        for home in homes {
            home.delegate = self
            for accessory in home.accessories { accessory.delegate = self }
        }
        isReady = true
        reloadValues()
    }

    /// Liest aktuelle Werte und abonniert Änderungen für alle angezeigten Merkmale.
    func reloadValues() {
        guard let home else { return }
        for accessory in home.accessories {
            guard let tile = DeviceTile(accessory: accessory) else { continue }
            for characteristic in tile.watched {
                characteristic.readValue { [weak self] _ in
                    Task { @MainActor in self?.revision += 1 }
                }
                if characteristic.properties.contains(HMCharacteristicPropertySupportsEventNotification),
                   !characteristic.isNotificationEnabled {
                    characteristic.enableNotification(true) { _ in }
                }
            }
        }
        revision += 1
    }
}

extension HomeStore: HMHomeManagerDelegate {
    nonisolated func homeManagerDidUpdateHomes(_ manager: HMHomeManager) {
        Task { @MainActor in self.reload() }
    }

    nonisolated func homeManager(_ manager: HMHomeManager, didUpdate status: HMHomeManagerAuthorizationStatus) {
        Task { @MainActor in self.revision += 1 }
    }
}

extension HomeStore: HMHomeDelegate {
    nonisolated func homeDidUpdateName(_ home: HMHome) { changed() }
    nonisolated func home(_ home: HMHome, didAdd accessory: HMAccessory) { Task { @MainActor in self.reload() } }
    nonisolated func home(_ home: HMHome, didRemove accessory: HMAccessory) { Task { @MainActor in self.reload() } }
    nonisolated func home(_ home: HMHome, didAdd room: HMRoom) { changed() }
    nonisolated func home(_ home: HMHome, didRemove room: HMRoom) { changed() }
    nonisolated func home(_ home: HMHome, didUpdate room: HMRoom, for accessory: HMAccessory) { changed() }
    nonisolated func home(_ home: HMHome, didAdd actionSet: HMActionSet) { changed() }
    nonisolated func home(_ home: HMHome, didRemove actionSet: HMActionSet) { changed() }

    nonisolated private func changed() {
        Task { @MainActor in self.revision += 1 }
    }
}

extension HomeStore: HMAccessoryDelegate {
    nonisolated func accessory(_ accessory: HMAccessory, service: HMService, didUpdateValueFor characteristic: HMCharacteristic) {
        changed()
    }

    nonisolated func accessoryDidUpdateReachability(_ accessory: HMAccessory) {
        changed()
    }
}
