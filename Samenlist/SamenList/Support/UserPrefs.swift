
import Foundation

enum GroupingMode: String, CaseIterable {
    case category, store
}

final class UserPrefs {
    static let shared = UserPrefs()
    private let kv = UserDefaults.standard

    var notificationsEnabled: Bool {
        get { kv.bool(forKey: "notificationsEnabled") }
        set { kv.set(newValue, forKey: "notificationsEnabled") }
    }

    var grouping: GroupingMode {
        get { GroupingMode(rawValue: kv.string(forKey: "grouping") ?? "category") ?? .category }
        set { kv.set(newValue.rawValue, forKey: "grouping") }
    }

    var approvalsRequired: Bool {
        get { kv.bool(forKey: "approvalsRequired") }
        set { kv.set(newValue, forKey: "approvalsRequired") }
    }
}
