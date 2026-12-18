import Foundation

// 全 App 唯一联网处：交路与运用查询。
// 车次 / 调图对比 / 站表全部离线（预置数据包，见 OfflineData.swift），不发任何请求。

enum TTError: LocalizedError {
    case message(String)
    var errorDescription: String? {
        switch self { case .message(let m): return m }
    }
}

enum HTTP {
    static func get(_ urlString: String) async throws -> Data {
        guard let url = URL(string: urlString) else { throw TTError.message("地址无效") }
        var req = URLRequest(url: url)
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15",
                     forHTTPHeaderField: "User-Agent")
        req.timeoutInterval = 20
        let (data, resp) = try await URLSession.shared.data(for: req)
        if let http = resp as? HTTPURLResponse, http.statusCode != 200 {
            throw TTError.message("服务器返回 \(http.statusCode)")
        }
        return data
    }
}

// MARK: - 交路 / 运用（联网）

final class RailService {
    static let shared = RailService()

    func sightings(train code: String) async throws -> [Sighting] {
        try await fetch("https://api.rail.re/train/\(code.uppercased())")
    }

    /// 车组号精确查（如 CRH2A2001）；只给车型（如 CRH2A）时按系列模糊查，返回该系列记录
    func sightings(emu: String) async throws -> [Sighting] {
        let normalized = emu.uppercased()
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: " ", with: "")
        return try await fetch("https://api.rail.re/emu/\(normalized)")
    }

    private func fetch(_ url: String) async throws -> [Sighting] {
        let data = try await HTTP.get(url)
        guard let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            throw TTError.message("交路数据没有返回可识别的内容")
        }
        return arr.compactMap { item in
            guard let date = item["date"] as? String,
                  let emu = item["emu_no"] as? String,
                  let train = item["train_no"] as? String else { return nil }
            return Sighting(date: date, emuNo: emu, trainNo: train)
        }.sorted { $0.date > $1.date }
    }
}
