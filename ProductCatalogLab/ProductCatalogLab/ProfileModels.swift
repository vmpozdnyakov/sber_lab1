import Foundation

struct ProfileData: Codable, Equatable {
    var name = ""
    var surname = ""
    var phone = ""
    var notes = ""
    var avatarData: Data?
    var avatarEmoji = Self.randomEmoji()

    static let emojis = ["👩‍💻", "🧑‍🚀", "🧑‍🎨", "🧑‍🔬", "🧑‍🏫", "🦸‍♀️", "🦊", "🐼"]

    private static func randomEmoji() -> String {
        emojis.randomElement() ?? "👤"
    }
}

enum PhoneValidator {
    /// Принимает российские номера в международном, федеральном и национальном формате.
    /// Разрешены пробелы, дефисы и скобки, но не буквы и другие символы.
    nonisolated static func isValidRussianPhone(_ value: String) -> Bool {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }

        let allowed = CharacterSet(charactersIn: "+0123456789 ()-")
        guard trimmed.unicodeScalars.allSatisfy(allowed.contains) else { return false }
        guard trimmed.filter({ $0 == "+" }).count <= 1,
              !trimmed.dropFirst().contains("+") else { return false }
        guard !trimmed.hasPrefix("+") || trimmed.hasPrefix("+7") else { return false }

        let digits = trimmed.filter(\.isNumber)
        let validAreaPrefixes: Set<Character> = ["3", "4", "8", "9"]

        if digits.count == 11 {
            guard digits.first == "7" || digits.first == "8" else { return false }
            return digits.dropFirst().first.map(validAreaPrefixes.contains) ?? false
        }

        if digits.count == 10 {
            return digits.first.map(validAreaPrefixes.contains) ?? false
        }

        return false
    }
}
