import AppIntents
import SwiftUI
import UIKit

/* The iPad's idle screen: when it is up, and the switches round it.

   An app can't open itself when an iPad is plugged in, so a Shortcuts
   automation does that (Charger › Is Connected › Open Idle Screen). Once
   Timetable is open and sees it is charging, it puts the idle screen up by
   itself and keeps the screen from sleeping; unplugged, it takes it down
   again. It can be opened by hand at any time too, on the battery or not,
   from Settings or the Shortcuts action, and then it stays up until it is
   closed. Closed by hand while charging, it stays closed until the iPad is
   next plugged in, or the app is next brought back. */
@MainActor @Observable
final class IdleMode {
    static let shared = IdleMode()

    private(set) var showing = false
    private(set) var charging = false

    private enum Reason { case charger, asked }
    private var reason: Reason?
    /// Closed by hand while plugged in.
    private var closedWhileCharging = false
    private var started = false

    static let onChargeKey = "idleOnCharge"
    static let bedtimeKey = "idleBedtime"
    static let wakeKey = "idleWake"
    /// Minutes after midnight.
    static let standardBedtime = 23 * 60
    static let standardWake = 6 * 60 + 30

    /// The idle screen is for the iPad; the phone has StandBy.
    static var isPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }

    /// Debug: `IDLE_TEST` in the scheme's environment, a list of words —
    /// `on` puts the screen up, `night` or `day` fixes the time of night,
    /// `music` plays a song that isn't there.
    static let testing: Set<String> = {
        #if DEBUG
        Set((ProcessInfo.processInfo.environment["IDLE_TEST"] ?? "").split(separator: ",").map(String.init))
        #else
        []
        #endif
    }()

    var onCharge: Bool {
        UserDefaults.standard.object(forKey: Self.onChargeKey) as? Bool ?? true
    }

    func start() {
        guard !started else { return }
        started = true
        if Self.testing.contains("on") { show(.asked) }
        guard Self.isPad else { return }
        UIDevice.current.isBatteryMonitoringEnabled = true
        NotificationCenter.default.addObserver(forName: UIDevice.batteryStateDidChangeNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { IdleMode.shared.update() }
        }
        update()
    }

    /// The app came back to the front: plugged in, that is the moment for the idle screen.
    func becameActive() {
        closedWhileCharging = false
        update()
    }

    func update() {
        guard Self.isPad else { return }
        let state = UIDevice.current.batteryState
        let plugged = state == .charging || state == .full
        if plugged != charging {
            charging = plugged
            if plugged { closedWhileCharging = false }
        }
        if charging, onCharge, !closedWhileCharging, !showing { show(.charger) }
        if !charging, showing, reason == .charger { hide() }
    }

    /// Up by hand, or from Shortcuts. The room is laid out for an iPad's screen.
    func open() {
        guard Self.isPad || Self.testing.contains("on") else { return }
        show(.asked)
    }

    /// Down by hand.
    func close() {
        if charging { closedWhileCharging = true }
        hide()
    }

    private func show(_ why: Reason) {
        reason = why
        withAnimation(.easeInOut(duration: 0.4)) { showing = true }
        UIApplication.shared.isIdleTimerDisabled = true
    }

    private func hide() {
        reason = nil
        withAnimation(.easeInOut(duration: 0.4)) { showing = false }
        UIApplication.shared.isIdleTimerDisabled = false
        Dimmer.shared.night(false)
    }

    /// Whether `date` falls between bedtime and getting up.
    static func isNight(at date: Date, bedtime: Int, wake: Int) -> Bool {
        if testing.contains("night") { return true }
        if testing.contains("day") { return false }
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        let m = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        return bedtime > wake ? (m >= bedtime || m < wake) : (m >= bedtime && m < wake)
    }
}

/* The screen turned right down at night, and put back as it was after:
   when morning comes, when the idle screen is closed, and when the app goes
   to the back. */
@MainActor
final class Dimmer {
    static let shared = Dimmer()
    private var before: CGFloat?

    private var screen: UIScreen? {
        UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.screen }.first
    }

    func night(_ on: Bool) {
        guard let screen else { return }
        if on {
            if before == nil { before = screen.brightness }
            screen.brightness = 0.04
        } else if let before {
            screen.brightness = before
            self.before = nil
        }
    }
}

// MARK: - Shortcuts

/* The Shortcuts action for the charger automation: Automation › New ›
   Charger › Is Connected › Run Immediately › Open Idle Screen. It opens
   Timetable on the idle screen whether or not "Show when charging" is on. */
struct OpenIdleScreenIntent: AppIntent {
    static let title: LocalizedStringResource = "Open Idle Screen"
    static let description = IntentDescription("Opens Timetable on the iPad's idle screen: the pixel room with the clock, your next school day, homework, Reminders and music.")
    static let supportedModes: IntentModes = .foreground(.immediate)

    @MainActor
    func perform() async throws -> some IntentResult {
        IdleMode.shared.open()
        return .result()
    }
}
