import Foundation

// MARK: - 交路本地缓存与收藏
// 车次 / 调图对比 / 站表为离线预置数据包，不走缓存、不联网。
// 交路联网查到后落本地，断网时显示上次缓存并标注更新时间。

struct RoutingCache: Codable {
    var key: String            // train-G1 / emu-CRH2A2001
    var savedAt: Date
    var sightings: [Sighting]
    var chain: [RoutingNode]
    var timetables: [String: [TrainStop]] = [:]
}

enum OfflineCache {
    private static var dir: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory,
                                            in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let d = base.appendingPathComponent("TietongCache", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }

    static func dayText(_ date: Date) -> String {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        fmt.timeZone = TimeZone(identifier: "Asia/Shanghai")
        return fmt.string(from: date)
    }

    static func updatedText(_ date: Date) -> String {
        let fmt = DateFormatter()
        fmt.timeZone = TimeZone(identifier: "Asia/Shanghai")
        fmt.dateFormat = Calendar.current.isDateInToday(date) ? "HH:mm" : "MM-dd HH:mm"
        return "更新于 \(fmt.string(from: date))"
    }

    // MARK: 交路缓存

    private static func routingFile(_ key: String) -> URL {
        dir.appendingPathComponent("routing-\(key).json")
    }

    static func saveRouting(key: String, sightings: [Sighting], chain: [RoutingNode],
                            timetables: [String: [TrainStop]] = [:]) {
        write(RoutingCache(key: key, savedAt: Date(), sightings: sightings, chain: chain,
                           timetables: timetables),
              to: routingFile(key))
    }

    static func loadRouting(key: String) -> RoutingCache? {
        read(RoutingCache.self, from: routingFile(key))
    }

    // MARK: 交路收藏（车次号 / 车组号，存本机）

    private static let favKey = "routing_favorites"

    static func favorites() -> [String] {
        UserDefaults.standard.stringArray(forKey: favKey) ?? []
    }

    static func isFavorite(_ code: String) -> Bool {
        favorites().contains(code.uppercased())
    }

    @discardableResult
    static func toggleFavorite(_ code: String) -> Bool {
        let c = code.uppercased()
        var list = favorites()
        if let i = list.firstIndex(of: c) {
            list.remove(at: i)
            UserDefaults.standard.set(list, forKey: favKey)
            return false
        }
        list.insert(c, at: 0)
        UserDefaults.standard.set(Array(list.prefix(30)), forKey: favKey)
        return true
    }

    // MARK: 读写

    private static func write<T: Encodable>(_ value: T, to url: URL) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(value) {
            try? data.write(to: url, options: .atomic)
        }
    }

    private static func read<T: Decodable>(_ type: T.Type, from url: URL) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(type, from: data)
    }
}
