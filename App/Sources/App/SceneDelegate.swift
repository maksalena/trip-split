import UIKit

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    private var coordinator: AppCoordinator?
    private var container: DependencyContainer?

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        window.tintColor = Theme.Color.accent
        let navigationController = UINavigationController()
        navigationController.navigationBar.prefersLargeTitles = true
        let container = DependencyContainer.live()
        let coordinator = AppCoordinator(navigationController: navigationController, container: container)
        self.container = container
        window.rootViewController = navigationController
        window.makeKeyAndVisible()
        self.window = window
        self.coordinator = coordinator
        coordinator.start()
        if let url = connectionOptions.urlContexts.first?.url { coordinator.handleOpen(url: url) }
    }

    /// Writes are asynchronous; ask iOS for a little time so nothing queued is lost if the app is suspended.
    func sceneDidEnterBackground(_ scene: UIScene) {
        guard let store = container?.store else { return }
        let task = BackgroundTask(name: "SaveTrips")
        Task { @MainActor in
            await store.flush()
            task.end()
        }
    }

    func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
        guard let url = URLContexts.first?.url else { return }
        coordinator?.handleOpen(url: url)
    }
}

/// Wraps a UIKit background task so it is ended exactly once (on completion or expiration).
@MainActor
private final class BackgroundTask {
    private var identifier: UIBackgroundTaskIdentifier = .invalid

    init(name: String) {
        identifier = UIApplication.shared.beginBackgroundTask(withName: name) { [weak self] in
            MainActor.assumeIsolated { self?.end() }
        }
    }

    func end() {
        guard identifier != .invalid else { return }
        UIApplication.shared.endBackgroundTask(identifier)
        identifier = .invalid
    }
}
