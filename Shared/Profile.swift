import Foundation
import Security

/* Whose timetable this is: a name, a form, and the classes picked from what
   that form is offered. Setup asks for it the first time the app is opened,
   and again whenever the name under the clock is tapped. It is kept in the
   app group's defaults, where the widgets can read it too.

   On the watch the defaults can go with the app: the phone sends the watch
   its own copy of the watch app when the phone's is installed, and that
   copy took the place of the one there and of all it had, so setup came
   back. So the watch app keeps a copy in the keychain as well (`Kept`),
   which outlives the app on the device, and takes the profile back from
   there when it finds its defaults empty. The phone and the Mac keep theirs
   through a new build, and have no copy. */
struct Profile: Codable, Hashable {
    var name = ""
    /// "11A" or "11B": one of TimetableData.forms.
    var form = ""
    /// The classes taken, by the names the timetable gives them. Guidance
    /// and the clubs are everyone's and are not listed.
    var subjects: Set<String> = []
    var clubs: [Club] = []

    /* The timetable only says "Service Clubs" and "Academic Clubs", so which
       club is yours is filled in here. `week` is 0 for Week 1 only, 1 for
       Week 2 only, nil for both. */
    struct Club: Codable, Hashable {
        var subject: String
        var week: Int?
        var name: String
        var room = ""
        var staff = ""
    }

    /// The app group the app and its widgets share. It is named again in the
    /// two .entitlements files; if the bundle ids change, change all three.
    static let group = "group.com.tigercho.ManageBacTimetable"

    private static let key = "profile"
    private static let changedKey = "profileChanged"
    private static var defaults: UserDefaults { UserDefaults(suiteName: group) ?? .standard }

    /// Whether this is the watch app, rather than the phone's or the Mac's,
    /// or a widget, which has a keychain of its own and only reads the defaults.
    private static let keepsCopy: Bool = {
        #if os(watchOS)
        Bundle.main.bundleURL.pathExtension == "app"
        #else
        false
        #endif
    }()
    /// Whether the keychain has been seen to hold a copy this run.
    private static var copied = false

    static func load() -> Profile? {
        guard let data = defaults.data(forKey: key) else { return keepsCopy ? restored() : nil }
        let profile = try? JSONDecoder().decode(Profile.self, from: data)
        // one saved before there was a copy in the keychain is copied there now
        if keepsCopy, !copied, let profile {
            copied = true
            if Kept.read() == nil { Kept.write(Kept(profile: profile, changed: changed)) }
        }
        return profile
    }

    /// When the saved profile came out of setup, on whichever device that
    /// was. The watch can be set up on its own, and goes by this in telling
    /// whether the phone's profile is newer than the one it has (DeviceLink).
    static var changed: Date {
        defaults.object(forKey: changedKey) as? Date ?? .distantPast
    }

    /// `changed` is now for a profile straight out of setup; one handed
    /// across from the phone keeps the time it was changed there.
    func save(changed: Date = .now) {
        Self.keep(self, changed: changed)
        if Self.keepsCopy { Kept.write(Kept(profile: self, changed: changed)) }
    }

    private static func keep(_ profile: Profile, changed: Date) {
        defaults.set(try? JSONEncoder().encode(profile), forKey: key)
        defaults.set(changed, forKey: changedKey)
    }

    /// The copy in the keychain, put back in the defaults, with the time it
    /// was changed, so the watch still knows it from a newer one on the phone.
    private static func restored() -> Profile? {
        guard let kept = Kept.read() else { return nil }
        keep(kept.profile, changed: kept.changed)
        copied = true
        return kept.profile
    }
}

/* The watch's copy of its profile in the keychain: a single item, on this
   device only, readable once the watch has been unlocked after starting, as
   the reminders are laid down in the background. */
private struct Kept: Codable {
    var profile: Profile
    var changed: Date

    private static let item: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "com.tigercho.ManageBacTimetable.profile",
        kSecAttrAccount as String: "profile",
    ]

    static func read() -> Kept? {
        var found: AnyObject?
        let query = item.merging([kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]) { $1 }
        guard SecItemCopyMatching(query as CFDictionary, &found) == errSecSuccess, let data = found as? Data else { return nil }
        return try? JSONDecoder().decode(Kept.self, from: data)
    }

    static func write(_ kept: Kept) {
        guard let data = try? JSONEncoder().encode(kept) else { return }
        let values: [String: Any] = [kSecValueData as String: data,
                                     kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
        if SecItemUpdate(item as CFDictionary, values as CFDictionary) == errSecItemNotFound {
            SecItemAdd(item.merging(values) { $1 } as CFDictionary, nil)
        }
    }
}
