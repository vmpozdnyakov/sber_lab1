import Foundation
import Combine

@MainActor
final class AppViewModel: ObservableObject {
    @Published var route: AppRoute
    @Published var loadingState: LoadingState = .idle
    @Published var products: [Product] = []
    @Published var users: [User] = []
    @Published var searchText = ""
    @Published var sortAscending: Bool
    @Published var authError: String?
    @Published var profile: ProfileData

    private let store: LocalStore
    private let apiService: APIServiceProtocol

    init(store: LocalStore? = nil, apiService: APIServiceProtocol? = nil) {
        let resolvedStore = store ?? LocalStore()
        self.store = resolvedStore
        self.apiService = apiService ?? APIService()
        self.sortAscending = resolvedStore.sortAscending
        self.profile = resolvedStore.profile
        self.route = resolvedStore.credentials == nil ? .registration : .login
    }

    var filteredProducts: [Product] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return query.isEmpty ? products : products.filter {
            $0.title.localizedCaseInsensitiveContains(query) || $0.category.localizedCaseInsensitiveContains(query)
        }
    }

    var sortedUsers: [User] {
        users.sorted {
            if sortAscending {
                return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            } else {
                return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedDescending
            }
        }
    }

    func register(login: String, password: String) {
        guard validate(login: login, password: password) else { return }
        store.credentials = Credentials(login: login, password: password)
        authError = nil
        route = .catalog
    }

    func login(login: String, password: String) {
        guard validate(login: login, password: password) else { return }
        guard store.credentials == Credentials(login: login, password: password) else {
            authError = "Неверный логин или пароль"
            return
        }

        authError = nil
        route = .catalog
    }

    func loadCatalog() async {
        guard loadingState != .loading else { return }
        loadingState = .loading

        do {
            async let loadedProducts = apiService.fetchProducts()
            async let loadedUsers = apiService.fetchUsers()
            let (productsResult, usersResult) = try await (loadedProducts, loadedUsers)
            products = productsResult
            users = usersResult
            loadingState = .loaded
        } catch {
            loadingState = .failed("Ошибка загрузки")
        }
    }

    func toggleSort() {
        sortAscending.toggle()
        store.sortAscending = sortAscending
    }

    func openProfile() {
        route = .profile
    }

    func saveProfile(_ profile: ProfileData) {
        self.profile = profile
        store.profile = profile
    }

    func logout() {
        store.clearSessionData()
        clearRuntimeState()
        route = .login
    }

    func resetLocalDataForTesting() {
        store.clearAll()
        clearRuntimeState()
        profile = ProfileData()
        route = .registration
    }

    private func clearRuntimeState() {
        products = []
        users = []
        searchText = ""
        sortAscending = true
        authError = nil
        loadingState = .idle
    }

    private func validate(login: String, password: String) -> Bool {
        let cleanLogin = login.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleanLogin.count >= 3 else {
            authError = "Логин должен содержать минимум 3 символа"
            return false
        }
        guard password.count >= 4 else {
            authError = "Пароль должен содержать минимум 4 символа"
            return false
        }
        return true
    }
}
