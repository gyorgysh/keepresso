import Foundation
import Observation

/// A missing filter or a failed read cannot establish that a named Focus is off.
public enum FocusReading: Equatable, Sendable {
    case unavailable
    /// The Keepresso filter answered and no Focus linked to it is on. Another Focus may be.
    case noConnectedFocus
    case inactive
    case active(String)

    public init(shortcutOutput: String?) {
        guard let line = shortcutOutput?.trimmingCharacters(in: .whitespacesAndNewlines),
              line.rangeOfCharacter(from: .newlines) == nil else { self = .unavailable; return }
        if line == "Keepresso:0:" { self = .inactive; return }
        let prefix = "Keepresso:1:"
        guard line.hasPrefix(prefix) else { self = .unavailable; return }
        let name = line.dropFirst(prefix.count).trimmingCharacters(in: .whitespaces)
        self = name.isEmpty ? .unavailable : .active(name)
    }
}

public struct FocusRule: Codable, Equatable, Hashable, Sendable {
    public var name: String
    public var isOn: Bool

    public init(name: String, isOn: Bool) {
        self.name = name
        self.isOn = isOn
    }

    public var label: String { L(isOn ? "%@ Focus is on" : "%@ Focus is off", name) }

    /// Filter names are typed by hand, so letter case must not decide a match.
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
    public var knownNames: Set<String> = []
    /// Only a system-reported name can be safely compared with the reader after filter removal.
    public var systemNames: Set<String> = []
    var allowsOffRules = false
    var readingIsVerified = false

    public init() {}

    public func isKnown(_ name: String) -> Bool {
        knownNames.contains { FocusRule.sameName($0, name) }
    }

    public func isSystemName(_ name: String) -> Bool {
        systemNames.contains { FocusRule.sameName($0, name) }
    }

    public func matches(_ rule: FocusRule) -> Bool? {
        guard isKnown(rule.name), rule.isOn || allowsOffRules else { return nil }
        switch reading {
        case .unavailable:
            return nil
        case .noConnectedFocus:
            // A removed filter also reads this way, so it can prove "on" false but never "off" true.
            return rule.isOn ? false : nil
        case .inactive, .active:
            guard rule.isOn || (readingIsVerified && isSystemName(rule.name)) else { return nil }
            if case .active(let name) = reading { return FocusRule.sameName(name, rule.name) == rule.isOn }
            return !rule.isOn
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
