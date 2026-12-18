import Foundation

struct Station: Identifiable, Hashable, Codable {
    var name: String
    var code: String      // 电报码，如 VNP
    var pinyin: String
    var abbr: String
    var id: String { code + name }
}

// 列车类型（2026-11-25 普速重排后口径：原 T 改 N、原 K 及无字头改 V；无 K/T/纯数字）
enum TrainType {
    static func name(for code: String) -> String {
        switch code.first {
        case "G": return "高速动车组"
        case "D": return "动车组"
        case "C": return "城际动车组"
        case "S": return "市域列车"
        case "Z": return "直达特快"
        case "N": return "特快"
        case "V": return "快速"
        case "Y": return "旅游列车"
        default: return "旅客列车"
        }
    }
    static let filterPrefixes = ["G", "D", "C", "S", "Z", "N", "V", "Y"]
}

struct Sighting: Identifiable, Hashable, Codable {
    var date: String
    var emuNo: String
    var trainNo: String
    var id: String { date + emuNo + trainNo }

    var emuDisplay: String {
        let s = emuNo.replacingOccurrences(of: "-", with: "")
        guard s.count > 4 else { return emuNo }
        let idx = s.index(s.endIndex, offsetBy: -4)
        let tail = String(s[idx...])
        if tail.allSatisfy({ $0.isNumber }) {
            return String(s[..<idx]) + "-" + tail
        }
        return emuNo
    }
    var modelName: String {
        var s = emuNo.replacingOccurrences(of: "-", with: "")
        while let last = s.last, last.isNumber { s.removeLast() }
        return s
    }
    var dateText: String { String(date.prefix(16)) }
}

/// 离线数据包经停站时刻（原生交路时空图用，本地取，不联网）
struct TrainStop: Hashable, Codable {
    var stationName: String
    var arrive: String    // HH:mm
    var depart: String    // HH:mm
    var stationNo: Int
}

struct RoutingNode: Identifiable, Hashable, Codable {
    var code: String
    var subtitle: String
    var id: String { code + subtitle }
}
