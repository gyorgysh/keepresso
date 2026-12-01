import Foundation
import Observation

/// Serializes the thermal guard's fan requests, including the handoff from Test Fans.
@MainActor @Observable
public final class ThermalFanHold {
    public enum Failure { case rejected, dropped }
    public private(set) var percent: Int?
    public private(set) var write: Task<Void, Never>?
    private var releasePending = false
    public var occupiesFans: Bool { percent != nil || write != nil || releasePending }

    private let helper: PrivilegedHelperCalling
    private let prepareBoost: @MainActor () async -> Void
    private let report: @MainActor (Failure) -> Void
    private var generation = 0
    private var ticksSinceCheck = 0
    private var checking = false

    public init(helper: PrivilegedHelperCalling, prepareBoost: @escaping @MainActor () async -> Void,
                report: @escaping @MainActor (Failure) -> Void) {
        self.helper = helper
        self.prepareBoost = prepareBoost
        self.report = report
    }

    public func set(_ requested: Int?) {
        guard requested != nil || occupiesFans else { return }
        generation &+= 1
        let request = generation
        let previous = write
        percent = requested
        releasePending = false
        write = Task { [helper] in
            await previous?.value
            guard request == generation else { return }
            if requested != nil {
                await prepareBoost()
                guard request == generation else { return }
            }
            let ok = await Task.detached { helper.setFanHold(requested != nil, percent: requested ?? 0) }.value
            guard request == generation else { return }
            if !ok, requested != nil {
                // Slow firmware refuses the first write. The helper keeps retrying and reports a drop.
                let answers = await Task.detached { helper.ping() }.value
                guard request == generation else { return }
                if answers {
                    write = nil
                    return
                }
            }
            write = nil
            releasePending = !ok
            if !ok, requested != nil {
                percent = nil
                report(.rejected)
            }
        }
    }

    public func tick(helperInstalled: Bool) {
        guard occupiesFans, write == nil, helperInstalled, !checking else { return }
        ticksSinceCheck += 1
        guard ticksSinceCheck >= 3 else { return }
        ticksSinceCheck = 0
        if releasePending {
            set(nil)
            return
        }
        checking = true
        let request = generation
        Task { [helper] in
            defer { checking = false }
            let dropped = await Task.detached { helper.fanHoldDropped() }.value
            guard dropped == true, request == generation else { return }
            set(nil)
            report(.dropped)
        }
    }
}
