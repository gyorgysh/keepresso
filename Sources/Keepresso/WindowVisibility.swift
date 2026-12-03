import SwiftUI
import AppKit

/// Reports whether the host window is actually on screen. `MenuBarExtra(.window)`
/// keeps its panel content view alive after the panel closes on current macOS
/// (ordered out, not destroyed). An off-screen tree that still observes
/// `@Observable` models and hosts `TimelineView` will:
/// - drive the display link / layout every frame (tens of percent CPU), and
/// - accumulate SwiftUI Observation nodes on every tick with no plateau.
///
/// Gating animations and, more importantly, unmounting the heavy panel body
/// while this reports false stops both. Real windows (Preferences, etc.) get
/// the same treatment when hidden or minimized.
///
/// Open and close are published asymmetrically: becoming visible is applied
/// immediately (so a reopen remounts content in the same turn AppKit ordered
/// the window on, with no blank shell), while becoming hidden is deferred off
/// the current SwiftUI update pass (a sync `@State` write mid-commit is
/// disallowed, and one extra mounted frame on close is harmless). A deferred
/// close re-checks ``last`` so a later sync open always wins.
struct WindowVisibilityReader: NSViewRepresentable {
    @Binding var isVisible: Bool

    /// When true, only AppKit `isVisible` counts (ordered out, closed, or
    /// minimized). Being covered by another window (the administrator
    /// password sheet, a full-screen app, etc.) does not report hidden.
    /// Menu-bar panels leave this false so a covered panel still tears down
    /// its animation and observation work.
    var ignoreOcclusion: Bool = false

    func makeNSView(context: Context) -> ReporterView {
        let view = ReporterView()
        view.ignoreOcclusion = ignoreOcclusion
        view.onChange = { isVisible = $0 }
        return view
    }

    func updateNSView(_ nsView: ReporterView, context: Context) {
        // Keep the binding current across SwiftUI identity churn, and re-probe
        // in case the window was ordered out without an occlusion note. When
        // AppKit has already ordered the window on (MenuBarExtra reopen), a
        // synchronous visible=true here remounts content in this layout pass.
        nsView.ignoreOcclusion = ignoreOcclusion
        nsView.onChange = { isVisible = $0 }
        nsView.probe()
    }

    final class ReporterView: NSView {
        var onChange: ((Bool) -> Void)?
        var ignoreOcclusion = false
        private var tokens: [NSObjectProtocol] = []
        private var isVisibleObservation: NSKeyValueObservation?
        private weak var observedWindow: NSWindow?
        private var last: Bool?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            clearTokens()
            guard let window else {
                probe()
                return
            }
            observedWindow = window
            probe()
            // MenuBarExtra panels are often ordered out without closing: key
            // alone misses that path, and occlusionState alone is "not
            // meaningful" when the window is not visible (Apple). Combine
            // isVisible with occlusion, and listen on every signal that can
            // flip either. KVO on isVisible catches order-on before the first
            // blank composite when the heavy body was torn down while closed.
            isVisibleObservation = window.observe(\.isVisible, options: [.new]) { [weak self] _, _ in
                self?.probe()
            }
            let names: [Notification.Name] = [
                NSWindow.didChangeOcclusionStateNotification,
                NSWindow.didBecomeKeyNotification,
                NSWindow.didResignKeyNotification,
                NSWindow.willCloseNotification,
                NSWindow.willBeginSheetNotification,
                NSWindow.didEndSheetNotification,
            ]
            for name in names {
                tokens.append(NotificationCenter.default.addObserver(
                    forName: name, object: window, queue: .main
                ) { [weak self] _ in
                    self?.probe()
                })
            }
        }

        func probe() {
            // An unattached new probe has no window state to publish. During
            // a detach, the previous window still owns the visibility state.
            guard let hostWindow = window ?? observedWindow else { return }
            report(Self.effectivelyVisible(hostWindow, ignoreOcclusion: ignoreOcclusion))
        }

        /// Ordered-out panels can still carry `.visible` in occlusionState;
        /// require AppKit's `isVisible` first, then (unless the host asked to
        /// ignore coverings) non-occluded. A window with a sheet open counts
        /// as visible even when covered: the sheet may send the user to
        /// another app (System Settings, Shortcuts), and unmounting the body
        /// would dismiss it.
        static func effectivelyVisible(_ window: NSWindow?, ignoreOcclusion: Bool) -> Bool {
            guard let window, window.isVisible else { return false }
            if ignoreOcclusion || window.attachedSheet != nil { return true }
            return window.occlusionState.contains(.visible)
        }

        private func report(_ visible: Bool) {
            guard visible != last else { return }
            last = visible
            if visible {
                onChange?(true)
            } else {
                // Defer the binding write: probe often runs during SwiftUI's
                // updateNSView / commit, where a sync false is disallowed. A
                // later sync open flips `last` back to true and this closes
                // as a no-op.
                //
                // Capture `onChange` strongly: during Window close the probe
                // view can be replaced before the async runs. Dropping the
                // false publish would leave a retained Window scene with its
                // heavy body still mounted.
                // SwiftUI can also replace or temporarily detach a probe
                // while its window stays visible. Recheck that window before
                // publishing: a stale detach must not unmount the new tree
                // and start a continuous hide/remount layout loop.
                let notify = onChange
                let hostWindow = window ?? observedWindow
                let ignoreOcclusion = ignoreOcclusion
                DispatchQueue.main.async { [weak self, weak hostWindow] in
                    guard !Self.effectivelyVisible(hostWindow, ignoreOcclusion: ignoreOcclusion) else { return }
                    if let self {
                        guard self.last == false else { return }
                        self.onChange?(false)
                    } else {
                        notify?(false)
                    }
                }
            }
        }

        private func clearTokens() {
            isVisibleObservation?.invalidate()
            isVisibleObservation = nil
            for token in tokens {
                NotificationCenter.default.removeObserver(token)
            }
            tokens.removeAll()
        }

        deinit {
            clearTokens()
        }
    }
}
