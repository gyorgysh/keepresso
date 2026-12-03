import Foundation
import Observation

/// Reads the current Focus by running the Keepresso Focus shortcut, which uses the
/// Shortcuts "Get Current Focus" action. It sees every Focus, including custom,
/// scheduled, and synced ones, and needs no extra permission.
///
/// Every run shows the Shortcuts indicator in the menu bar, so once the Keepresso
/// Focus filter has reported a change, runs happen on filter deliveries and only
/// rarely on a timer.
@MainActor
@Observable
public final class FocusConnection {
    public let observations = FocusObservations()
    public private(set) var names: [String]
    public var reading: FocusReading { observations.reading }
    /// Nil until the shortcut has run once, then whether the last run answered.
    public private(set) var shortcutResponding: Bool?
    public private(set) var checking = false
    /// Whether a Keepresso Focus filter has reported a change on this Mac.
    public private(set) var filterSeen: Bool

    @ObservationIgnored private var readTask: Task<Void, Never>?
    @ObservationIgnored private var startedAt: TimeInterval?
    @ObservationIgnored private var answeredAt: TimeInterval?
    @ObservationIgnored private var attemptedAt: TimeInterval?
    @ObservationIgnored private var generation = 0
    private let defaults: UserDefaults
    private static let namesKey = "focusNames"
    private static let filterSeenKey = "focusFilterSeen"

    /// How often the shortcut runs while a Focus rule is in use and no filter reports changes.
    public static let pollInterval: TimeInterval = 15
    /// With a filter reporting changes, a slow safety net for a Focus that has no filter.
    public static let filterPollInterval: TimeInterval = 600
    /// A run still going after this long is abandoned.
    public static let stuckAfter: TimeInterval = 20

    public var refreshInterval: TimeInterval { filterSeen ? Self.filterPollInterval : Self.pollInterval }
    /// A reading older than this no longer counts, so a few failed runs drop it.
    var staleAfter: TimeInterval { refreshInterval * 3 + 5 }

    private let now: () -> TimeInterval
    private let readShortcut: () async -> FocusReading

    public init(defaults: UserDefaults,
                now: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime },
                readShortcut: @escaping () async -> FocusReading) {
        self.now = now
        self.readShortcut = readShortcut
        self.defaults = defaults
        names = defaults.stringArray(forKey: Self.namesKey) ?? []
        filterSeen = defaults.bool(forKey: Self.filterSeenKey)
    }

    /// A Keepresso Focus filter turned on or off: read the Focus on the next refresh.
    public func filterDidChange() {
        if !filterSeen {
            filterSeen = true
            defaults.set(true, forKey: Self.filterSeenKey)
        }
        invalidate(keepReading: true)
    }

    /// Runs the shortcut now, for example while the user is setting it up.
    public func checkNow() async {
        guard !checking else { return }
        checking = true
        defer { checking = false }
        invalidate(keepReading: true)
        await refresh()?.value
    }

    /// Forgets the current reading, for example after the Mac wakes.
    public func invalidate() { invalidate(keepReading: false) }

    private func invalidate(keepReading: Bool) {
        generation += 1
        readTask?.cancel()
        readTask = nil
        startedAt = nil
        attemptedAt = nil
        if !keepReading {
            answeredAt = nil
            publish(.unavailable)
        }
    }

    /// Starts a run when one is due.
    @discardableResult
    public func refresh() -> Task<Void, Never>? {
        let instant = now()
        if let startedAt, instant - startedAt > Self.stuckAfter { invalidate(keepReading: true) }
        if let answeredAt, instant - answeredAt > staleAfter {
            self.answeredAt = nil
            publish(.unavailable)
        }
        guard readTask == nil,
              attemptedAt.map({ instant - $0 >= refreshInterval }) ?? true else { return readTask }
        startedAt = instant
        attemptedAt = instant
        let token = generation
        readTask = Task {
            let result = await readShortcut()
            guard token == generation, !Task.isCancelled else { return }
            if result == .unavailable {
                if shortcutResponding != false { shortcutResponding = false }
            } else {
                if shortcutResponding != true { shortcutResponding = true }
                answeredAt = now()
                publish(result)
            }
            startedAt = nil
            readTask = nil
        }
        return readTask
    }

    /// Adds a name to the list offered when picking a Focus.
    public func remember(_ rawName: String) {
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        var merged = names.filter { !FocusRule.sameName($0, name) }
        merged.append(name)
        merged.sort { $0.localizedStandardCompare($1) == .orderedAscending }
        if merged != names { names = merged }
        if defaults.stringArray(forKey: Self.namesKey) != merged { defaults.set(merged, forKey: Self.namesKey) }
    }

    private func publish(_ value: FocusReading) {
        // Prefer the spelling the system reports over a hand-typed one.
        if case .active(let name) = value, !names.contains(name) { remember(name) }
        if observations.reading != value { observations.reading = value }
    }
}
