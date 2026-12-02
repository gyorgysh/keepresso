import Foundation

/// Live system readings added to `keepresso status --json` and the MCP
/// `get_status` result. The calling process reads them itself, at call time,
/// through public APIs that need no permission, so the app writes nothing
/// extra to disk and exposes nothing the caller could not read on its own.
/// Anything macOS gates behind a privacy permission (Wi-Fi names, calendar,
/// camera or microphone owners) is deliberately absent.
public struct SystemReadings: Codable, Equatable, Sendable {
    public struct Battery: Codable, Equatable, Sendable {
        /// `ac`, `battery`, or `unknown`: what powers the Mac right now.
        public var source: String
        public var hasBattery: Bool
        public var charging: Bool
        /// 0 to 100, nil without a battery or a reading.
        public var percent: Int?

        public init(source: String, hasBattery: Bool, charging: Bool, percent: Int?) {
            self.source = source
            self.hasBattery = hasBattery
            self.charging = charging
            self.percent = percent
        }
    }

    public struct Displays: Codable, Equatable, Sendable {
        public var total: Int
        public var external: Int

        public init(total: Int, external: Int) {
            self.total = total
            self.external = external
        }
    }

    public var takenAt: Date
    public var battery: Battery
    public var lowPowerMode: Bool
    /// `nominal`, `fair`, `serious`, or `critical`, the macOS thermal state.
    public var thermalPressure: String
    public var displays: Displays

    public init(
        takenAt: Date,
        battery: Battery,
        lowPowerMode: Bool,
        thermalPressure: String,
        displays: Displays
    ) {
        self.takenAt = takenAt
        self.battery = battery
        self.lowPowerMode = lowPowerMode
        self.thermalPressure = thermalPressure
        self.displays = displays
    }

    /// The JSON name of a thermal pressure level.
    public static func name(of level: ThermalPressureLevel) -> String {
        switch level {
        case .nominal: return "nominal"
        case .fair: return "fair"
        case .serious: return "serious"
        case .critical: return "critical"
        }
    }

    /// Builds readings from the injected sources, so tests use fakes.
    public static func read(
        power: PowerSourceMonitoring,
        displays: DisplayMonitoring,
        thermal: () -> ThermalPressureLevel,
        lowPowerMode: () -> Bool,
        now: Date
    ) -> SystemReadings {
        let snapshot = power.current
        let display = displays.current
        return SystemReadings(
            takenAt: now,
            battery: Battery(
                source: snapshot.provider.rawValue,
                hasBattery: snapshot.hasBattery,
                charging: snapshot.isCharging,
                percent: snapshot.hasBattery ? snapshot.percentage : nil
            ),
            lowPowerMode: lowPowerMode(),
            thermalPressure: name(of: thermal()),
            displays: Displays(total: display.totalDisplayCount, external: display.externalDisplayCount)
        )
    }

    /// One read from the real system. Called only when a caller asks for
    /// status, never on a timer.
    public static func current() -> SystemReadings {
        read(
            power: IOKitPowerSourceMonitor(),
            displays: CoreGraphicsDisplayMonitor(),
            thermal: { level(of: ProcessInfo.processInfo.thermalState) },
            lowPowerMode: { ProcessInfo.processInfo.isLowPowerModeEnabled },
            now: Date()
        )
    }

    static func level(of state: ProcessInfo.ThermalState) -> ThermalPressureLevel {
        switch state {
        case .nominal: return .nominal
        case .fair: return .fair
        case .serious: return .serious
        case .critical: return .critical
        @unknown default: return .serious
        }
    }
}
