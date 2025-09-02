#if LOCAL_ONLY
import Foundation
import UIKit

final class CloudKitManager {
    static let shared = CloudKitManager()
    var onItemsChanged: (([ShoppingItem]) -> Void)?

    private(set) var items: [ShoppingItem] = [] {
        didSet { onItemsChanged?(items) }
    }

    func start(completion: @escaping (Bool) -> Void) { completion(true) }

    func presentShare(from presenter: UIViewController) {
        let ac = UIAlertController(title: "Delen niet beschikbaar",
                                   message: "Schakel iCloud in met een Developer account om te delen.",
                                   preferredStyle: .alert)
        ac.addAction(UIAlertAction(title: "OK", style: .default))
        presenter.present(ac, animated: true)
    }

    func addItem(_ item: ShoppingItem, completion: @escaping (Bool) -> Void) {
        items.insert(item, at: 0); completion(true)
    }
    func updateItem(_ item: ShoppingItem, completion: @escaping (Bool) -> Void) {
        if let i = items.firstIndex(where: { $0.id == item.id }) { items[i] = item }
        completion(true)
    }
    func deleteItem(id: String, completion: @escaping (Bool) -> Void) {
        items.removeAll { $0.id == id }; completion(true)
    }

    func acceptShare(metadata: Any, completion: @escaping (Bool) -> Void) { completion(false) }
    func handleRemoteNotification(_ userInfo: [AnyHashable: Any]) {}
}
#endif
