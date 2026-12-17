import Foundation

struct ProductResponse: Decodable {
    let products: [Product]
}

struct Product: Codable, Identifiable, Equatable {
    let id: Int
    let title: String
    let description: String
    let category: String
    let price: Double
    let thumbnail: URL?
}

struct User: Codable, Identifiable, Equatable {
    let id: Int
    let name: String
    let username: String
    let email: String
    let phone: String
    let company: Company
}

struct Company: Codable, Equatable {
    let name: String
}

struct Credentials: Codable, Equatable {
    let login: String
    let password: String
}

enum AppRoute: Equatable {
    case registration
    case login
    case catalog
    case profile
}

enum AuthMode {
    case registration
    case login

    var title: String {
        self == .registration ? "Регистрация" : "Вход"
    }

    var buttonTitle: String {
        self == .registration ? "Зарегистрироваться" : "Войти"
    }
}

enum LoadingState: Equatable {
    case idle
    case loading
    case loaded
    case failed(String)
}
