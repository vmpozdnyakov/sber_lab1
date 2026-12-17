import UIKit
import Combine
import SwiftUI

@MainActor
final class AppCoordinator {
    private let window: UIWindow
    private let viewModel: AppViewModel
    private var cancellables = Set<AnyCancellable>()
    private var currentRoute: AppRoute?

    init(window: UIWindow) {
        self.window = window
        self.viewModel = AppViewModel()
    }

    func start() {
        viewModel.$route
            .removeDuplicates()
            .sink { [weak self] route in
                self?.show(route)
            }
            .store(in: &cancellables)
    }

    private func show(_ route: AppRoute) {
        guard currentRoute != route else { return }
        currentRoute = route

        let rootViewController: UIViewController
        switch route {
        case .registration:
            rootViewController = AuthViewController(mode: .registration, viewModel: viewModel)
        case .login:
            rootViewController = AuthViewController(mode: .login, viewModel: viewModel)
        case .catalog:
            let catalog = CatalogViewController(viewModel: viewModel)
            rootViewController = UINavigationController(rootViewController: catalog)
        case .profile:
            rootViewController = UIHostingController(
                rootView: ProfileScreen(viewModel: viewModel)
            )
        }

        UIView.transition(
            with: window,
            duration: 0.25,
            options: [.transitionCrossDissolve, .allowAnimatedContent]
        ) {
            self.window.rootViewController = rootViewController
        }
    }
}
