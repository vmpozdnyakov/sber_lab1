import Foundation

protocol APIServiceProtocol {
    func fetchProducts() async throws -> [Product]
    func fetchUsers() async throws -> [User]
}

enum APIError: LocalizedError {
    case invalidResponse

    var errorDescription: String? {
        "Сервер вернул некорректный ответ"
    }
}

struct APIService: APIServiceProtocol {
    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    func fetchProducts() async throws -> [Product] {
        let url = URL(string: "https://dummyjson.com/products?limit=12")!
        let response: ProductResponse = try await request(url)
        return response.products
    }

    func fetchUsers() async throws -> [User] {
        let url = URL(string: "https://jsonplaceholder.typicode.com/users")!
        return try await request(url)
    }

    private func request<T: Decodable>(_ url: URL) async throws -> T {
        let (data, response) = try await session.data(from: url)

        guard let httpResponse = response as? HTTPURLResponse,
              (200...299).contains(httpResponse.statusCode) else {
            throw APIError.invalidResponse
        }

        return try JSONDecoder().decode(T.self, from: data)
    }
}
