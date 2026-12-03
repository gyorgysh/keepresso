import Foundation
import Observation

/// What the Keepresso Focus shortcut last reported. A failed read never counts as "off".
public enum FocusReading: Equatable, Sendable {
    case unavailable
    case inactive
    case active(String)

    /// Parses `Keepresso:<count>:<name>`. The name alone decides: some macOS
    /// versions report a count of 0 while a Focus is on, so the count is ignored.
    public init(shortcutOutput: String?) {
        guard let line = shortcutOutput?.trimmingCharacters(in: .whitespacesAndNewlines),
              line.rangeOfCharacter(from: .newlines) == nil else { self = .unavailable; return }
        let parts = line.split(separator: ":", maxSplits: 2, omittingEmptySubsequences: false)
        guard parts.count == 3, parts[0] == "Keepresso",
              !parts[1].isEmpty, parts[1].allSatisfy(\.isASCII), parts[1].allSatisfy(\.isNumber)
        else { self = .unavailable; return }
        let name = parts[2].trimmingCharacters(in: .whitespaces)
        self = name.isEmpty ? .inactive : .active(name)
    }
}

public struct FocusRule: Codable, Equatable, Hashable, Sendable {
    /// Nil matches any Focus.
    public var name: String?
    public var isOn: Bool

    public init(name: String? = nil, isOn: Bool) {
        self.name = name
        self.isOn = isOn
    }

    public var label: String {
        if let name { return L(isOn ? "%@ Focus is on" : "%@ Focus is off", name) }
        return L(isOn ? "Any Focus is on" : "No Focus is on")
    }

    /// Focus names are typed by hand, so letter case must not decide a match.
    public static func sameName(_ a: String, _ b: String) -> Bool {
        a.compare(b, options: .caseInsensitive) == .orderedSame
    }
}

public protocol FocusMonitoring {
    func matches(_ rule: FocusRule) -> Bool?
}

/// The host publishes observations on the same thread that ticks the engine.
@Observable
public final class FocusObservations: FocusMonitoring {
    public var reading: FocusReading = .unavailable

    public init() {}

    public func matches(_ rule: FocusRule) -> Bool? {
        switch reading {
        case .unavailable:
            return nil
        case .inactive:
            return !rule.isOn
        case .active(let activeName):
            guard let name = rule.name else { return rule.isOn }
            return FocusRule.sameName(activeName, name) == rule.isOn
        }
    }
}

final class FocusTrigger: Trigger {
    let rule: FocusRule
    let monitor: FocusMonitoring

    init(rule: FocusRule, monitor: FocusMonitoring) {
        self.rule = rule
        self.monitor = monitor
    }

    var label: String { rule.label }
    func isSatisfied() -> Bool { monitor.matches(rule) == true }
}
