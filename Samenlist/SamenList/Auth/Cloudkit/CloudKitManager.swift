#if !LOCAL_ONLY
import Foundation
import CloudKit
import UIKit




private struct FamilyRef: Codable {
    let recordName: String
    let zoneName: String
    let ownerName: String?
    let scopeRaw: Int

    var scope: CKDatabase.Scope { CKDatabase.Scope(rawValue: scopeRaw) ?? .private }
    var zoneID: CKRecordZone.ID { .init(zoneName: zoneName, ownerName: ownerName) }
    var recordID: CKRecord.ID { .init(recordName: recordName, zoneID: zoneID) }
}

final class CloudKitManager {

    static let shared = CloudKitManager()
    private init() {}

    // Public items
    private(set) var items: [ShoppingItem] = [] {
        didSet { DispatchQueue.main.async { self.onItemsChanged?(self.items) } }
    }
    var onItemsChanged: (([ShoppingItem]) -> Void)?

    // Family context
    private var family: FamilyRef?
    private var started = false
    private let defaultsKey = "CKM.currentFamilyRef"

    private let container = CKContainer.default()
    private var privateDB: CKDatabase { container.privateCloudDatabase }
    private var sharedDB: CKDatabase { container.sharedCloudDatabase }

    // MARK: Start

    func start(completion: @escaping (Bool) -> Void) {
        // Prevent duplicate work
        if started {
            fetchItems { _ in completion(true) }
            return
        }
        started = true

        if let ref = loadRef() {
            self.family = ref
            self.subscribeToChangesIfNeeded()
            self.fetchItems { _ in completion(true) }   // <-- add `_ in`
            return
        }

        createFamilyIfNeeded { ok in
            if ok {
                self.subscribeToChangesIfNeeded()
                self.fetchItems { _ in }               // <-- keep `_ in`
            }
            completion(ok)
        }
    }


    private func createFamilyIfNeeded(completion: @escaping (Bool) -> Void) {
        let zoneID = CKRecordZone.ID(zoneName: "family-\(UUID().uuidString)")
        let zone = CKRecordZone(zoneID: zoneID)
        privateDB.save(zone) { [weak self] _, err in
            if let err = err { print("Zone save error:", err); completion(false); return }
            let familyID = CKRecord.ID(recordName: "family-root", zoneID: zoneID)
            let family = CKRecord(recordType: "Family", recordID: familyID)
            family["name"] = "Mijn familie" as CKRecordValue

            self?.privateDB.save(family) { _, err in
                if let err = err { print("Family save error:", err); completion(false); return }
                let ref = FamilyRef(recordName: familyID.recordName,
                                    zoneName: zoneID.zoneName,
                                    ownerName: zoneID.ownerName,
                                    scopeRaw: CKDatabase.Scope.private.rawValue)
                self?.saveRef(ref)
                self?.family = ref
                completion(true)
            }
        }
    }

    // MARK: Share

    func presentShare(from presenter: UIViewController) {
        guard let ref = family else { return }
        database(for: ref).fetch(withRecordID: ref.recordID) { [weak self] root, err in
            if let err = err { print("Fetch family error:", err); return }
            guard let root = root, let self = self else { return }

            let share = CKShare(rootRecord: root)
            share[CKShare.SystemFieldKey.title] = "SamenList familie" as CKRecordValue

            let op = CKModifyRecordsOperation(recordsToSave: [root, share], recordIDsToDelete: nil)
            op.savePolicy = .allKeys
            op.modifyRecordsCompletionBlock = { _, _, error in
                if let error = error { print("Share save error:", error) }
            }
            self.database(for: ref).add(op)

            DispatchQueue.main.async {
                let vc = UICloudSharingController(share: share, container: self.container)
                vc.modalPresentationStyle = .formSheet
                presenter.present(vc, animated: true)
            }
        }
    }

    func acceptShare(metadata: CKShare.Metadata, completion: @escaping (Bool) -> Void) {
        let op = CKAcceptSharesOperation(shareMetadatas: [metadata])
        op.perShareResultBlock = { meta, result in
            switch result {
            case .success:
                let rootID = meta.rootRecordID
                let ref = FamilyRef(recordName: rootID.recordName,
                                    zoneName: rootID.zoneID.zoneName,
                                    ownerName: rootID.zoneID.ownerName,
                                    scopeRaw: CKDatabase.Scope.shared.rawValue)
                self.saveRef(ref)
                self.family = ref
            case .failure(let err):
                print("Accept share error:", err)
            }
        }
        op.acceptSharesResultBlock = { result in
            switch result {
            case .success:
                self.subscribeToChangesIfNeeded()
                self.fetchItems { _ in }
                completion(true)
            case .failure(let err):
                print("acceptSharesResult error:", err)
                completion(false)
            }
        }
        container.add(op)
    }

    // MARK: CRUD

    func addItem(_ item: ShoppingItem, completion: @escaping (Bool) -> Void) {
        guard let ref = family else { completion(false); return }
        let record = CKRecord(recordType: "ShoppingItem",
                              recordID: .init(recordName: item.id, zoneID: ref.zoneID))
        record["name"] = item.name as CKRecordValue
        if let c = item.category { record["category"] = c as CKRecordValue }
        if let s = item.store { record["store"] = s as CKRecordValue }
        record["isDone"] = item.isDone as CKRecordValue
        record["createdAt"] = item.createdAt as CKRecordValue
        record["updatedAt"] = item.updatedAt as CKRecordValue
        record.parent = CKRecord.Reference(recordID: ref.recordID, action: .none)

        database(for: ref).save(record) { [weak self] _, err in
            if let err = err { print("Add item error:", err); completion(false); return }
            self?.fetchItems { _ in }
            completion(true)
        }
    }

    func updateItem(_ item: ShoppingItem, completion: @escaping (Bool) -> Void) {
        guard let ref = family else { completion(false); return }
        let db = database(for: ref)
        db.fetch(withRecordID: .init(recordName: item.id, zoneID: ref.zoneID)) { [weak self] rec, err in
            if let rec = rec {
                rec["name"] = item.name as CKRecordValue
                if let c = item.category { rec["category"] = c as CKRecordValue } else { rec["category"] = nil }
                if let s = item.store { rec["store"] = s as CKRecordValue } else { rec["store"] = nil }
                rec["isDone"] = item.isDone as CKRecordValue
                rec["updatedAt"] = Date() as CKRecordValue
                db.save(rec) { _, e in
                    if let e = e { print("Update error:", e); completion(false); return }
                    self?.fetchItems { _ in }
                    completion(true)
                }
            } else if let err = err {
                print("Fetch for update error:", err); completion(false)
            }
        }
    }

    func deleteItem(id: String, completion: @escaping (Bool) -> Void) {
        guard let ref = family else { completion(false); return }
        database(for: ref).delete(withRecordID: .init(recordName: id, zoneID: ref.zoneID)) { [weak self] _, err in
            if let err = err { print("Delete error:", err); completion(false); return }
            self?.fetchItems { _ in }
            completion(true)
        }
    }

    // MARK: Fetch

    func fetchItems(completion: @escaping (Bool) -> Void) {
        guard let ref = family else { completion(false); return }
        let db = database(for: ref)

        let pred = NSPredicate(format: "parent == %@", CKRecord.Reference(recordID: ref.recordID, action: .none))
        let q = CKQuery(recordType: "ShoppingItem", predicate: pred)
        let op = CKQueryOperation(query: q)
        op.resultsLimit = 500

        var found: [ShoppingItem] = []
        op.recordMatchedBlock = { _, result in
            if case let .success(rec) = result, let item = Self.item(from: rec) { found.append(item) }
        }
        op.queryResultBlock = { [weak self] result in
            switch result {
            case .success:
                self?.items = found
                completion(true)
            case .failure(let err):
                print("Query error:", err)
                completion(false)
            }
        }
        db.add(op)
    }

    private static func item(from rec: CKRecord) -> ShoppingItem? {
        guard let name = rec["name"] as? String else { return nil }
        let category = rec["category"] as? String
        let store = rec["store"] as? String
        let isDone = rec["isDone"] as? Bool ?? false
        let created = rec["createdAt"] as? Date ?? Date()
        let updated = rec["updatedAt"] as? Date ?? Date()
        return ShoppingItem(id: rec.recordID.recordName,
                            name: name,
                            category: category,
                            store: store,
                            isDone: isDone,
                            createdAt: created,
                            updatedAt: updated)
    }

    // MARK: Push subscription

    private func subscribeToChangesIfNeeded() {
        guard let ref = family else { return }
        let db = database(for: ref)

        let pred = NSPredicate(format: "parent == %@", CKRecord.Reference(recordID: ref.recordID, action: .none))
        let subID = "items-\(ref.recordName)-\(ref.zoneName)-\(ref.scopeRaw)"

        let sub = CKQuerySubscription(recordType: "ShoppingItem",
                                      predicate: pred,
                                      subscriptionID: subID,
                                      options: [.firesOnRecordCreation, .firesOnRecordUpdate, .firesOnRecordDeletion])

        let info = CKSubscription.NotificationInfo()
        info.shouldSendContentAvailable = true
        sub.notificationInfo = info

        db.save(sub) { _, err in
            if let err = err { print("Subscription error:", err) }
        }
    }

    func handleRemoteNotification(_ userInfo: [AnyHashable: Any]) {
        fetchItems { _ in }
    }

    // MARK: helpers

    private func database(for ref: FamilyRef) -> CKDatabase {
        switch ref.scope {
        case .private: return privateDB
        case .shared:  return sharedDB
        default:       return privateDB
        }
    }
    private func loadRef() -> FamilyRef? {
        guard let data = UserDefaults.standard.data(forKey: defaultsKey) else { return nil }
        return try? JSONDecoder().decode(FamilyRef.self, from: data)
    }
    private func saveRef(_ ref: FamilyRef) {
        if let data = try? JSONEncoder().encode(ref) {
            UserDefaults.standard.set(data, forKey: defaultsKey)
        }
    }
}
#endif
