import HomeKit

/// Ein Gerät, wie es auf dem Dashboard erscheint.
/// Unterstützt: Licht (mit Helligkeit), Steckdosen, Schalter, Temperatur-/Luftfeuchtesensoren, Heizungsthermostate.
struct DeviceTile: Identifiable {
    enum Kind { case light, outlet, `switch`, sensor, thermostat }

    let accessory: HMAccessory
    let kind: Kind
    let power: HMCharacteristic?
    let brightness: HMCharacteristic?
    let temperature: HMCharacteristic?
    let humidity: HMCharacteristic?
    let targetTemperature: HMCharacteristic?
    let heatingState: HMCharacteristic?

    var id: UUID { accessory.uniqueIdentifier }
    var name: String { accessory.name }
    var isReachable: Bool { accessory.isReachable }
    var isOn: Bool { (power?.value as? NSNumber)?.boolValue ?? false }
    var brightnessValue: Int? { (brightness?.value as? NSNumber)?.intValue }
    var targetValue: Double? { (targetTemperature?.value as? NSNumber)?.doubleValue }
    /// Thermostat heizt gerade (aktueller Heizstatus = 1).
    var isHeating: Bool { (heatingState?.value as? NSNumber)?.intValue == 1 }

    var watched: [HMCharacteristic] {
        [power, brightness, temperature, humidity, targetTemperature, heatingState].compactMap { $0 }
    }

    var symbol: String {
        switch kind {
        case .light: isOn ? "lightbulb.fill" : "lightbulb"
        case .outlet: isOn ? "poweroutlet.type.f.fill" : "poweroutlet.type.f"
        case .switch: "switch.2"
        case .sensor: "thermometer.medium"
        case .thermostat: isHeating ? "heater.vertical.fill" : "heater.vertical"
        }
    }

    var temperatureText: String? {
        guard let value = (temperature?.value as? NSNumber)?.doubleValue else { return nil }
        return Self.format(celsius: value)
    }

    var humidityText: String? {
        guard let value = (humidity?.value as? NSNumber)?.intValue else { return nil }
        return "\(value) %"
    }

    var targetText: String? { targetValue.map(Self.format(celsius:)) }

    /// Erlaubter Bereich und Schrittweite der Solltemperatur laut Gerät.
    var targetRange: ClosedRange<Double> {
        let meta = targetTemperature?.metadata
        let lower = meta?.minimumValue?.doubleValue ?? 10
        let upper = meta?.maximumValue?.doubleValue ?? 30
        return lower...max(lower, upper)
    }
    var targetStep: Double { max(targetTemperature?.metadata?.stepValue?.doubleValue ?? 0.5, 0.5) }

    static func format(celsius: Double) -> String {
        Measurement(value: celsius, unit: UnitTemperature.celsius)
            .formatted(.measurement(width: .abbreviated, usage: .asProvided,
                                    numberFormatStyle: .number.precision(.fractionLength(1))))
    }

    init?(accessory: HMAccessory) {
        func service(_ type: String) -> HMService? {
            accessory.services.first { $0.serviceType == type }
        }
        func characteristic(_ type: String, in service: HMService?) -> HMCharacteristic? {
            service?.characteristics.first { $0.characteristicType == type }
        }

        self.accessory = accessory
        // Viele Sensoren (z. B. Raumklima-Sensoren) liefern Temperatur und Luftfeuchte im selben Gerät.
        let humidityChar = characteristic(HMCharacteristicTypeCurrentRelativeHumidity, in: service(HMServiceTypeHumiditySensor))

        if let s = service(HMServiceTypeThermostat) {
            kind = .thermostat
            power = nil; brightness = nil
            temperature = characteristic(HMCharacteristicTypeCurrentTemperature, in: s)
            targetTemperature = characteristic(HMCharacteristicTypeTargetTemperature, in: s)
            heatingState = characteristic(HMCharacteristicTypeCurrentHeatingCooling, in: s)
            humidity = characteristic(HMCharacteristicTypeCurrentRelativeHumidity, in: s) ?? humidityChar
        } else if let s = service(HMServiceTypeLightbulb) {
            kind = .light
            power = characteristic(HMCharacteristicTypePowerState, in: s)
            brightness = characteristic(HMCharacteristicTypeBrightness, in: s)
            temperature = nil; humidity = nil; targetTemperature = nil; heatingState = nil
        } else if let s = service(HMServiceTypeOutlet) {
            kind = .outlet
            power = characteristic(HMCharacteristicTypePowerState, in: s)
            brightness = nil; temperature = nil; humidity = nil; targetTemperature = nil; heatingState = nil
        } else if let s = service(HMServiceTypeSwitch) {
            kind = .switch
            power = characteristic(HMCharacteristicTypePowerState, in: s)
            brightness = nil; temperature = nil; humidity = nil; targetTemperature = nil; heatingState = nil
        } else if service(HMServiceTypeTemperatureSensor) != nil || humidityChar != nil {
            kind = .sensor
            power = nil; brightness = nil; targetTemperature = nil; heatingState = nil
            temperature = characteristic(HMCharacteristicTypeCurrentTemperature, in: service(HMServiceTypeTemperatureSensor))
            humidity = humidityChar
        } else {
            return nil   // Weitere Gerätetypen (Rollos, Schlösser …) können später ergänzt werden.
        }

        if watched.isEmpty { return nil }
    }
}
