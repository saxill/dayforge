import Foundation

struct MangaWidgetItem: Codable, Equatable, Identifiable {
    var id: String
    var title: String
    var read: Double
    var latest: Double
    var latestAt: Date?
    var cover: Data?
}

struct MangaWidgetSnapshot: Codable, Equatable {
    var items: [MangaWidgetItem] = []
}

enum MangaWidgetStore {
    private static var defaults: UserDefaults { UserDefaults(suiteName: "group.com.omnirush.dayforge") ?? .standard }
    private static let key = "mangaWidgetSnapshot"

    static var snapshot: MangaWidgetSnapshot {
        get {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return defaults.data(forKey: key).flatMap { try? decoder.decode(MangaWidgetSnapshot.self, from: $0) } ?? MangaWidgetSnapshot()
        }
        set {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            defaults.set(try? encoder.encode(newValue), forKey: key)
        }
    }
}
