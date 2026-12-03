import Foundation
import Observation

/// Reads the current Focus from the Keepresso Focus filter, and optionally from the
/// Keepresso Focus shortcut, which is the only source that can prove a Focus is off.
@MainActor
@Observable
public final class FocusConnection {
    public let observations = FocusObservations()
    public private(set) var names: [String]
    public var reading: FocusReading { observations.reading }
    public private(set) var readerEnabled: Bool
    /// Nil until the reader has been tried since it was enabled.
    public private(set) var readerResponding: Bool?

    @ObservationIgnored private var refreshTask: Task<Void, Never>?
    @ObservationIgnored private var startedAt: TimeInterval?
    @ObservationIgnored private var refreshedAt: TimeInterval?
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var readerFailures = 0
    @ObservationIgnored private var readerDueAt: TimeInterval = 0
    @ObservationIgnored private var lastFilterReading: FocusReading?
    @ObservationIgnored private var lastDirect: (reading: FocusReading, at: TimeInterval)?
    private let defaults: UserDefaults
    private static let systemNamesKey = "verifiedSystemFocusNames"
    private static let namesKey = "verifiedFocusNames"
    private static let readerKey = "focusReaderEnabled"

    /// How often the filter is read.
    public static let refreshInterval: TimeInterval = 10
    /// Running the shortcut launches a process, so it runs less often than the filter read.
    public static let readerInterval: TimeInterval = 30
    /// A reader that keeps failing (never imported, deleted, renamed) is retried at most this rarely.
    public static let readerMaxBackoff: TimeInterval = 600
    /// How long a reader answer stands in for a fresh one between reader runs.
    public static let directLifetime: TimeInterval = 90
    /// A read still running after this long is abandoned.
    public static let stuckAfter: TimeInterval = 20
    /// A published reading older than this no longer counts.
    public static let staleAfter: TimeInterval = 30

    private let now: () -> TimeInterval
    private let readFilter: () async throws -> String?
    private let readShortcut: () async -> FocusReading

    /// `readFilter` throws when the filter cannot be read and returns nil when no
    /// Focus linked to it is on.
    public init(defaults: UserDefaults,
                now: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime },
                readFilter: @escaping () async throws -> String?,
                readShortcut: @escaping () async -> FocusReading) {
        self.now = now
        self.readFilter = readFilter
        self.readShortcut = readShortcut
        self.defaults = defaults
        names = defaults.stringArray(forKey: Self.namesKey) ?? []
        readerEnabled = defaults.bool(forKey: Self.readerKey)
        observations.knownNames = Set(names)
        observations.systemNames = Set(defaults.stringArray(forKey: Self.systemNamesKey) ?? [])
        observations.allowsOffRules = readerEnabled
    }

    public func setReaderEnabled(_ enabled: Bool) {
        readerEnabled = enabled
        observations.allowsOffRules = enabled
        defaults.set(enabled, forKey: Self.readerKey)
        readerResponding = nil
        readerFailures = 0
        readerDueAt = 0
        invalidate()
    }

    /// Forgets the current reading, for example after the Mac wakes.
    public func invalidate() {
        requestRefresh()
        publish(.unavailable)
    }

    /// Reads again on the next refresh but keeps the current reading until then,
    /// so a repeated filter delivery does not blink a held rule off.
    public func requestRefresh() {
        generation += 1
        refreshTask?.cancel()
        refreshTask = nil
        startedAt = nil
        refreshedAt = nil
        lastFilterReading = nil
        lastDirect = nil
        if readerFailures == 0 { readerDueAt = 0 }
    }

    /// Starts a read when one is due. `needsReader` allows the optional shortcut to
    /// resolve a missing filter. `eagerReader` skips the reader's normal spacing (not its
    /// failure backoff), for the editor while the user is setting it up.
    @discardableResult
    public func refresh(needsReader: Bool = true, eagerReader: Bool = false) -> Task<Void, Never>? {
        let instant = now()
        if let startedAt, instant - startedAt > Self.stuckAfter { invalidate() }
        if let refreshedAt, instant - refreshedAt > Self.staleAfter { invalidate() }
        guard refreshTask == nil,
              refreshedAt.map({ instant - $0 >= Self.refreshInterval }) ?? true else { return refreshTask }
        startedAt = instant
        let token = generation
        refreshTask = Task {
            var result: FocusReading
            do {
                let name = try await readFilter()?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                result = name.isEmpty ? .noConnectedFocus : .active(name)
            } catch {
                result = .unavailable
            }
            guard token == generation, !Task.isCancelled else { return }
            if lastFilterReading != result {
                lastFilterReading = result
                lastDirect = nil
                if readerFailures == 0 { readerDueAt = 0 }
            }
            var verified = false
            if case .active(let name) = result { verified = observations.isSystemName(name) }
            let useReader = readerEnabled && needsReader && !verified
            if useReader, now() >= readerDueAt || (eagerReader && readerFailures == 0) {
                let direct = await readShortcut()
                guard token == generation, !Task.isCancelled else { return }
                recordReader(direct)
            }
            if useReader, let lastDirect, now() - lastDirect.at < Self.directLifetime {
                result = lastDirect.reading
                verified = true
            }
            publish(result, verified: verified)
            startedAt = nil
            refreshedAt = now()
            refreshTask = nil
        }
        return refreshTask
    }

    public func remember(_ rawName: String) {
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        // Another instance (an intent run before the app finished launching) may have stored names too.
        var merged = defaults.stringArray(forKey: Self.namesKey) ?? []
        for known in names + [name] where !merged.contains(where: { FocusRule.sameName($0, known) }) {
            merged.append(known)
        }
        storeNames(merged)
    }

    private func rememberSystemName(_ name: String) {
        var merged = defaults.stringArray(forKey: Self.systemNamesKey) ?? []
        if !merged.contains(where: { FocusRule.sameName($0, name) }) { merged.append(name) }
        observations.systemNames = Set(merged)
        defaults.set(merged.sorted(), forKey: Self.systemNamesKey)
        // Prefer the spelling the system uses over a hand-typed one.
        let stored = defaults.stringArray(forKey: Self.namesKey) ?? names
        storeNames(stored.filter { !FocusRule.sameName($0, name) } + [name])
    }

    private func storeNames(_ list: [String]) {
        let sorted = list.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        observations.knownNames = Set(sorted)
        if sorted != names { names = sorted }
        if defaults.stringArray(forKey: Self.namesKey) != sorted { defaults.set(sorted, forKey: Self.namesKey) }
    }

    private func recordReader(_ direct: FocusReading) {
        let instant = now()
        if direct == .unavailable {
            lastDirect = nil
            readerFailures += 1
            readerResponding = false
            readerDueAt = instant + min(Self.readerInterval * pow(2, Double(readerFailures)), Self.readerMaxBackoff)
            return
        }
        readerFailures = 0
        if readerResponding != true { readerResponding = true }
        readerDueAt = instant + Self.readerInterval
        lastDirect = (direct, instant)
        if case .active(let name) = direct { rememberSystemName(name) }
    }

    private func publish(_ value: FocusReading, verified: Bool = false) {
        if case .active(let name) = value, !observations.isKnown(name) { remember(name) }
        if observations.readingIsVerified != verified { observations.readingIsVerified = verified }
        if observations.reading != value { observations.reading = value }
    }
}
