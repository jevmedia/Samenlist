import Foundation

final class SettingsSync {
    static let shared = SettingsSync()
    private let kvs = NSUbiquitousKeyValueStore.default

    private let keys: [String] = [
        "notificationsEnabled","notifyOnAdd","notifyOnCheck",
        "approvalsRequired","sortMode","groupByStore",
        "autosuggest","suggestionsLimit","appearance"
    ]

    func start() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleKVSUpdate(_:)),
            name: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
            object: kvs
        )
        kvs.synchronize()
        // eerste load: haal iCloud waarden binnen
        for k in keys {
            if let obj = kvs.object(forKey: k) {
                UserDefaults.standard.set(obj, forKey: k)
            }
        }
    }

    func set(_ value: Any, forKey key: String) {
        // schrijf naar beide kanten
        if let b = value as? Bool { kvs.set(b, forKey: key) }
        else if let i = value as? Int { kvs.set(i, forKey: key) }
        else if let s = value as? String { kvs.set(s, forKey: key) }
        kvs.synchronize()
        UserDefaults.standard.set(value, forKey: key)
    }

    @objc private func handleKVSUpdate(_ note: Notification) {
        guard let userInfo = note.userInfo,
              let changedKeys = userInfo[NSUbiquitousKeyValueStoreChangedKeysKey] as? [String] else { return }
        for k in changedKeys where keys.contains(k) {
            let obj = kvs.object(forKey: k)
            UserDefaults.standard.set(obj, forKey: k)
        }
    }
}

