
import UIKit

final class ShareController: NSObject {
    func presentShare(from presenter: UIViewController) {
        let text = "Deel SamenList met je familie"
        let ac = UIActivityViewController(activityItems: [text], applicationActivities: nil)
        presenter.present(ac, animated: true)
    }
}
