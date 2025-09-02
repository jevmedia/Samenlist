
import CoreData

final class PersistenceController {
    static let shared = PersistenceController()

    let container: NSPersistentContainer

    private init(inMemory: Bool = false) {
        container = NSPersistentContainer(name: "SamenList")
        if inMemory {
            container.persistentStoreDescriptions.first?.url = URL(fileURLWithPath: "/dev/null")
        }

        container.loadPersistentStores { _, error in
            if let error = error { fatalError("Store error: \(error)") }
        }

        container.viewContext.automaticallyMergesChangesFromParent = true
        container.viewContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(self.storeDidChange(_:)),
            name: .NSPersistentStoreRemoteChange,
            object: container.persistentStoreCoordinator
        )
    }

    @objc private func storeDidChange(_ note: Notification) {
        NotificationCenter.default.post(name: .didReceiveRemoteChange, object: nil)
    }

    func save() {
        let context = container.viewContext
        guard context.hasChanges else { return }
        do { try context.save() } catch { print("Save error:", error) }
    }
}

extension Notification.Name {
    static let didReceiveRemoteChange = Notification.Name("didReceiveRemoteChange")
}
