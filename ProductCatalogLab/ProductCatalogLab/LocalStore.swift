import Foundation

final class LocalStore {
    private enum Keys {
        static let credentials = "savedCredentials"
        static let sortAscending = "sortAscending"
        static let hasSortPreference = "hasSortPreference"
        static let profile = "savedProfile"
    }

    private let defaults: UserDefaults
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var credentials: Credentials? {
        get {
            guard let data = defaults.data(forKey: Keys.credentials) else { return nil }
            return try? decoder.decode(Credentials.self, from: data)
        }
        set {
            if let newValue, let data = try? encoder.encode(newValue) {
                defaults.set(data, forKey: Keys.credentials)
            } else {
                defaults.removeObject(forKey: Keys.credentials)
            }
        }
    }

    var sortAscending: Bool {
        get {
            guard defaults.bool(forKey: Keys.hasSortPreference) else { return true }
            return defaults.bool(forKey: Keys.sortAscending)
        }
        set {
            defaults.set(newValue, forKey: Keys.sortAscending)
            defaults.set(true, forKey: Keys.hasSortPreference)
        }
    }

    var profile: ProfileData {
        get {
            guard let data = defaults.data(forKey: Keys.profile),
                  let profile = try? decoder.decode(ProfileData.self, from: data) else {
                return ProfileData()
            }
            return profile
        }
        set {
            guard let data = try? encoder.encode(newValue) else { return }
            defaults.set(data, forKey: Keys.profile)
        }
    }

    func clearAll() {
        defaults.removeObject(forKey: Keys.credentials)
        defaults.removeObject(forKey: Keys.profile)
        clearSessionData()
    }

    func clearSessionData() {
        defaults.removeObject(forKey: Keys.sortAscending)
        defaults.removeObject(forKey: Keys.hasSortPreference)
    }
}
