import UIKit

class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene,
               willConnectTo session: UISceneSession,
               options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }

        let window = UIWindow(windowScene: windowScene)

        // Start met jouw lijst
        let root = UINavigationController(rootViewController: ListViewController())

        window.rootViewController = root
        self.window = window
        window.makeKeyAndVisible()

        print("Scene connected") // zie je dit in de console? Dan is je window ok
    }
}
