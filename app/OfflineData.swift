import Foundation
import Compression

// MARK: - 离线时刻数据包（预置进包，完全离线）
// trains.json.gz：12,127 趟 / 3,293 站，服务期 2026-12-01 至 2027-03-06
// 来源 wensimehrp/chinese-railway-gtfs，CC BY 4.0，已做格式转换（关于页署名）

struct OfflineStop: Hashable {
    var stationIdx: Int
    var arriveMin: Int   // 开行日 00:00 起算分钟，可 >1440
    var departMin: Int
}

struct OfflineTrain: Identifiable, Hashable {
    var code: String
    var fromName: String
    var toName: String
    var service: String
    var stops: [OfflineStop]
    var id: String { code }
    var prefix: String { String(code.prefix(1)) }
    var typeName: String { TrainType.name(for: code) }
    var onlyFirstLast: Bool { stops.count <= 2 }
}

struct TrainResult: Identifiable, Hashable {
    var train: OfflineTrain
    var fromStop: OfflineStop
    var toStop: OfflineStop
    var id: String { train.code }
    var departMin: Int { fromStop.departMin }
    var arriveMin: Int { toStop.arriveMin }
    var durationMin: Int { max(0, arriveMin - departMin) }
}

final class OfflineData {
    static let shared = OfflineData()

    private(set) var meta: [String: Any] = [:]
    private(set) var stations: [Station] = []          // 下标即 stationIdx
    // 同名站一对多：离线包有 25 个站名各有两个电报码下标（坐标相同、同一车站），
    // 查询须对全部同名下标取并集，只取一个会漏掉停在另一个码下的车次。
    private var stationIndicesByName: [String: [Int]] = [:]
    private var services: [String: [Bool]] = [:]
    private(set) var trains: [OfflineTrain] = []
    private var trainByCode: [String: OfflineTrain] = [:]
    private var trainsByStation: [Int: [Int]] = [:]   // stationIdx -> train 下标
    private(set) var loadError: String?

    var feedVersion: String { (meta["feed_version"] as? String) ?? "20261216" }
    var feedStartText: String { "2026-12-01" }
    var feedEndText: String { "2027-03-06" }
    var trainCount: Int { trains.count }
    var stationCount: Int { stations.count }

    // 日历基准 2026-12-01，共 96 天
    private let calendarBase: Date = {
        var c = DateComponents(); c.year = 2026; c.month = 12; c.day = 1
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")
        return Calendar(identifier: .gregorian).date(from: c)!
    }()
    private let calendarDays = 96

    private init() { load() }

    func dayOffset(for date: Date) -> Int? {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        let d = cal.startOfDay(for: date)
        let base = cal.startOfDay(for: calendarBase)
        let off = cal.dateComponents([.day], from: base, to: d).day ?? -1
        return (0..<calendarDays).contains(off) ? off : nil
    }

    var packDateRange: ClosedRange<Date> {
        calendarBase...calendarBase.addingTimeInterval(TimeInterval(calendarDays - 1) * 86400)
    }

    func runs(_ train: OfflineTrain, on date: Date) -> Bool {
        guard let off = dayOffset(for: date), let days = services[train.service], off < days.count else { return false }
        return days[off]
    }

    /// 离线查询：出发站到到达站、按开行日历过滤。
    /// 同名站（两个电报码）全部下标取并集、按车次去重，避免漏车。
    func query(from: Station, to: Station, date: Date) -> [TrainResult] {
        guard let fis = stationIndicesByName[from.name],
              let tis = stationIndicesByName[to.name] else { return [] }
        let fiSet = Set(fis), tiSet = Set(tis)
        var candidateIdx = Set<Int>()
        for fi in fis { candidateIdx.formUnion(trainsByStation[fi] ?? []) }
        var out: [TrainResult] = []
        for idx in candidateIdx {
            let t = trains[idx]
            guard runs(t, on: date) else { continue }
            guard let fs = t.stops.first(where: { fiSet.contains($0.stationIdx) }),
                  let ts = t.stops.first(where: { tiSet.contains($0.stationIdx) }),
                  fs.departMin < ts.arriveMin
                    || (t.stops.firstIndex(where: { fiSet.contains($0.stationIdx) }) ?? 99)
                        < (t.stops.firstIndex(where: { tiSet.contains($0.stationIdx) }) ?? -1)
            else { continue }
            out.append(TrainResult(train: t, fromStop: fs, toStop: ts))
        }
        return out.sorted { $0.departMin < $1.departMin }
    }

    /// 同名站的规范下标（第一个），供地图线网去重用
    func canonicalStationIdx(_ idx: Int) -> Int {
        guard stations.indices.contains(idx) else { return idx }
        return stationIndicesByName[stations[idx].name]?.first ?? idx
    }

    func stationName(_ idx: Int) -> String {
        stations.indices.contains(idx) ? stations[idx].name : ""
    }

    func searchStations(_ keyword: String) -> [Station] {
        let k = keyword.trimmingCharacters(in: .whitespaces)
        // 同名站只显示一个（两个电报码是同一车站，查询已合并）
        func dedupByName(_ list: [Station]) -> [Station] {
            var seen = Set<String>()
            return list.filter { seen.insert($0.name).inserted }
        }
        if k.isEmpty { return Array(dedupByName(stations).prefix(80)) }
        let up = k.uppercased()
        let matched = stations.filter { $0.name.contains(k) || $0.code == up || $0.code.hasPrefix(up) }
            .sorted { ($0.name == k ? 0 : 1) < ($1.name == k ? 0 : 1) }
        return Array(dedupByName(matched).prefix(120))
    }

    /// 交路时空图用：按车次号取离线停站时刻（本地，不联网）
    func timetable(code: String) -> [TrainStop]? {
        let c = code.uppercased()
        let train = trainByCode[c] ?? c.split(separator: "/").compactMap { part -> OfflineTrain? in
            // G692/3 -> G692 或 G693
            let head = String(c.prefix(while: { $0.isLetter }))
            let digits = c.dropFirst(head.count).prefix(while: { $0.isNumber })
            if part == c.split(separator: "/").first { return trainByCode[head + digits] }
            let tail = String(part)
            let base = String(digits.dropLast(tail.count))
            return trainByCode[head + base + tail]
        }.first
        guard let t = train else { return nil }
        return t.stops.enumerated().map { i, s in
            TrainStop(stationName: stationName(s.stationIdx),
                      arrive: fmtMin(s.arriveMin), depart: fmtMin(s.departMin),
                      stationNo: i + 1)
        }
    }


    // MARK: - 按车次号查询（离线包，不联网）

    /// 车次号规范化：去空格、转大写（如 g21 -> G21）
    static func normalizedTrainCode(_ raw: String) -> String {
        raw.uppercased().filter { !$0.isWhitespace }
    }

    /// 精确按车次号查（不分大小写）；查不到返回 nil，不编造
    func train(code raw: String) -> OfflineTrain? {
        trainByCode[Self.normalizedTrainCode(raw)]
    }

    /// 部分车次号候选：精确命中排第一，其余按车次号前缀匹配（如 G2 -> G2、G21、G200…）
    func searchTrains(_ raw: String, limit: Int = 50) -> [OfflineTrain] {
        let q = Self.normalizedTrainCode(raw)
        guard !q.isEmpty else { return [] }
        var out: [OfflineTrain] = []
        if let exact = trainByCode[q] { out.append(exact) }
        let rest = trains.filter { $0.code != q && $0.code.hasPrefix(q) }
            .sorted { a, b in
                // 同前缀下短号在前、数字小在前
                if a.code.count != b.code.count { return a.code.count < b.code.count }
                return a.code < b.code
            }
        out.append(contentsOf: rest)
        return Array(out.prefix(limit))
    }

    func searchTrainCount(_ raw: String) -> Int {
        let q = Self.normalizedTrainCode(raw)
        guard !q.isEmpty else { return 0 }
        return trains.reduce(0) { $0 + ($1.code.hasPrefix(q) ? 1 : 0) }
    }

    func station(named name: String) -> Station? {
        stationIndicesByName[name]?.first.map { stations[$0] }
    }

    /// 整趟车的结果（始发站 -> 终到站），供车次号查询进详情
    func fullResult(for train: OfflineTrain) -> TrainResult? {
        guard let first = train.stops.first, let last = train.stops.last else { return nil }
        return TrainResult(train: train, fromStop: first, toStop: last)
    }

    // MARK: - 同城替代站（离线包站名推断，缺数据不编造组合）
    // 地区归属推断口径：以站名城市前缀为主——若某站名以另一站名为前缀
    // （如「锦州北」以「锦州」为前缀、「北京朝阳」以「北京」为前缀），
    // 归入该城市；城市站本身则收录所有同前缀站。少数站名不带城市前缀的
    // 常用站用下表人工补充（仅列确属该市的站）。推断不到的站只算它自己，
    // 不硬凑组合。结果页会标明每趟实际出发/到达站，请用户自行确认。

    private static let manualCityExtras: [String: [String]] = [
        "北京": ["清河", "大兴机场", "亦庄"],
        "武汉": ["汉口", "武昌", "天河机场"],
        "深圳": ["福田", "光明城"],
        "成都": ["天府机场", "双流机场", "犀浦"],
        "重庆": ["沙坪坝", "江北机场"],
        "南京": ["仙林", "江宁"],
        "天津": ["滨海", "滨海北", "军粮城北"],
        "上海": ["南翔北", "安亭北"],
        "杭州": ["临平南"],
        "郑州": ["新郑机场"],
        "青岛": ["红岛"],
        "福州": ["长乐东"],
        "济南": ["大明湖"],
        "石家庄": ["正定机场"],
        // 机场站（站名不带城市名，2026-12-18 审计补入；均已逐字核对离线包站表）
        "广州": ["白云机场北", "白云机场东"],
        "三亚": ["凤凰机场"],
        "徐州": ["观音机场"],
        "银川": ["河东机场"],
        "南宁": ["吴圩机场"],
        "兰州": ["中川机场东"],
    ]

    /// 该站所属城市名（推断不到返回站名本身）
    func cityName(forStationName name: String) -> String {
        // 人工补充表反查（如清河 -> 北京）
        for (city, extras) in Self.manualCityExtras where extras.contains(name) {
            return city
        }
        // 最长站名前缀：锦州北->锦州、北京朝阳->北京、石家庄北->石家庄
        var best: String? = nil
        for st in stations where st.name != name && name.hasPrefix(st.name) && st.name.count >= 2 {
            if best == nil || st.name.count > best!.count { best = st.name }
        }
        if let best { return best }
        // 兜底：去掉方向后缀后若有同前缀站（如某北/某南而某站本身不在包内）
        for suffix in ["北", "南", "东", "西"] where name.hasSuffix(suffix) && name.count > 2 {
            let base = String(name.dropLast())
            if stations.contains(where: { $0.name.hasPrefix(base) && $0.name != name }) {
                return base
            }
        }
        return name
    }

    /// 同城站列表（含本站，去重；推断不到同城站时只有本站）
    func sameCityStations(for station: Station) -> [Station] {
        let city = cityName(forStationName: station.name)
        var seen = Set<String>()
        var out: [Station] = []
        func add(_ st: Station) {
            if seen.insert(st.name).inserted { out.append(st) }
        }
        // 城市站本身排第一，其余同前缀站随后，人工补充站最后
        if let base = self.station(named: city) { add(base) }
        for st in stations where st.name.hasPrefix(city) { add(st) }
        for extra in Self.manualCityExtras[city] ?? [] {
            if let st = self.station(named: extra) { add(st) }
        }
        if out.isEmpty { add(station) }
        // 本站不在推断列表里时补上（如人工表外的站）
        if !seen.contains(station.name) { add(station) }
        return out
    }

    struct SameCityAlternative: Identifiable, Hashable {
        var from: Station
        var to: Station
        var result: TrainResult
        var id: String { result.train.code + "|" + from.name + "|" + to.name }
    }

    /// 同城其他站组合查询：出发城市站 × 到达城市站，排除原组合，按发车时刻排序
    func sameCityAlternatives(from: Station, to: Station, date: Date,
                              limit: Int = 60) -> [SameCityAlternative] {
        let fromCity = sameCityStations(for: from)
        let toCity = sameCityStations(for: to)
        guard fromCity.count > 1 || toCity.count > 1 else { return [] }
        var out: [SameCityAlternative] = []
        for f in fromCity {
            for t in toCity {
                if f.name == from.name && t.name == to.name { continue }
                if f.name == t.name { continue }
                for r in query(from: f, to: t, date: date) {
                    out.append(SameCityAlternative(from: f, to: t, result: r))
                }
            }
        }
        return Array(out.sorted { $0.result.departMin < $1.result.departMin }.prefix(limit))
    }

    // MARK: - 疑似改号候选（调图对比，离线包推测，不写死）
    // 口径：原车次调图后不开行时，在「调图后开行、调图前不开行」的新增车次里找
    // 始发终到相同、发到时刻相近（各差 <=60 分）、停站序列相近者，按综合分排序。
    // 只是推测，界面措辞用「疑似改号」，无候选如实说未找到，不编造。

    struct RenumberCandidate: Identifiable, Hashable {
        var train: OfflineTrain
        var departDiffMin: Int   // 与原车次始发时刻差（分钟，绝对值）
        var arriveDiffMin: Int   // 与原车次终到时刻差
        var commonStops: Int     // 共同停站数
        var oldStopCount: Int
        var newStopCount: Int
        var id: String { train.code }
        var basisText: String {
            let dep = departDiffMin == 0 ? "始发时刻相同" : "始发时刻差 \(departDiffMin) 分钟"
            let arr = arriveDiffMin == 0 ? "终到时刻相同" : "终到时刻差 \(arriveDiffMin) 分钟"
            return "始发终到相同（\(train.fromName) → \(train.toName)）· \(dep) · \(arr) · 共同停站 \(commonStops)/\(max(oldStopCount, newStopCount)) 站"
        }
    }

    func renumberCandidates(for old: OfflineTrain, before: Date, after: Date,
                            limit: Int = 3) -> [RenumberCandidate] {
        guard let oldFirst = old.stops.first, let oldLast = old.stops.last else { return [] }
        // 共同停站按站名算：同名站两个电报码下标是同一车站
        let oldStopSet = Set(old.stops.map { stationName($0.stationIdx) })
        var scored: [(score: Double, cand: RenumberCandidate)] = []
        for t in trains where t.code != old.code
            && t.fromName == old.fromName && t.toName == old.toName
            && runs(t, on: after) && !runs(t, on: before) {
            guard let f = t.stops.first, let l = t.stops.last else { continue }
            let depDiff = abs(f.departMin - oldFirst.departMin)
            let arrDiff = abs(l.arriveMin - oldLast.arriveMin)
            guard depDiff <= 60, arrDiff <= 60 else { continue }
            let common = oldStopSet.intersection(Set(t.stops.map { stationName($0.stationIdx) })).count
            let sim = Double(common) / Double(max(old.stops.count, t.stops.count, 1))
            // 综合分越小越像：时刻差 + 停站不重合惩罚
            let score = Double(depDiff + arrDiff) + (1 - sim) * 120
            guard score <= 110 else { continue }
            scored.append((score, RenumberCandidate(
                train: t, departDiffMin: depDiff, arriveDiffMin: arrDiff,
                commonStops: common, oldStopCount: old.stops.count,
                newStopCount: t.stops.count)))
        }
        return scored.sorted { $0.score < $1.score }.prefix(limit).map(\.cand)
    }

    private func load() {
        guard let url = Bundle.main.url(forResource: "trains.json", withExtension: "gz"),
              let gz = try? Data(contentsOf: url) else {
            loadError = "离线数据包缺失"; return
        }
        guard let raw = Self.gunzip(gz),
              let obj = try? JSONSerialization.jsonObject(with: raw) as? [String: Any] else {
            loadError = "离线数据包解析失败"; return
        }
        meta = (obj["meta"] as? [String: Any]) ?? [:]
        let stArr = (obj["stations"] as? [[String]]) ?? []
        stations = stArr.map { Station(name: $0.count > 1 ? $0[1] : "", code: $0.first ?? "", pinyin: "", abbr: "") }
        for (i, s) in stations.enumerated() { stationIndicesByName[s.name, default: []].append(i) }
        if let svc = obj["services"] as? [String: String] {
            services = svc.mapValues { $0.map { $0 == "1" } }
        }
        let trArr = (obj["trains"] as? [[String: Any]]) ?? []
        trains = trArr.compactMap { d in
            guard let code = d["c"] as? String else { return nil }
            let stopsRaw = (d["stops"] as? [[Int]]) ?? []
            let stops = stopsRaw.compactMap { a -> OfflineStop? in
                a.count >= 3 ? OfflineStop(stationIdx: a[0], arriveMin: a[1], departMin: a[2]) : nil
            }
            return OfflineTrain(code: code,
                                fromName: (d["from"] as? String) ?? "",
                                toName: (d["to"] as? String) ?? "",
                                service: (d["svc"] as? String) ?? "",
                                stops: stops)
        }
        for (i, t) in trains.enumerated() {
            trainByCode[t.code] = t
            for s in t.stops { trainsByStation[s.stationIdx, default: []].append(i) }
        }
        if trains.isEmpty { loadError = "离线数据包为空" }
    }

    /// gzip 解压：剥 gzip 头尾后用 Compression 框架 raw deflate 解码
    static func gunzip(_ data: Data) -> Data? {
        let bytes = [UInt8](data)
        guard bytes.count > 18, bytes[0] == 0x1f, bytes[1] == 0x8b, bytes[2] == 8 else { return nil }
        let flags = bytes[3]
        var pos = 10
        if flags & 0x04 != 0 { // FEXTRA
            guard pos + 2 <= bytes.count else { return nil }
            let xlen = Int(bytes[pos]) | (Int(bytes[pos + 1]) << 8)
            pos += 2 + xlen
        }
        if flags & 0x08 != 0 { // FNAME
            while pos < bytes.count, bytes[pos] != 0 { pos += 1 }
            pos += 1
        }
        if flags & 0x10 != 0 { // FCOMMENT
            while pos < bytes.count, bytes[pos] != 0 { pos += 1 }
            pos += 1
        }
        if flags & 0x02 != 0 { pos += 2 } // FHCRC
        guard pos < bytes.count - 8 else { return nil }
        let isize = Int(bytes[bytes.count - 4]) | (Int(bytes[bytes.count - 3]) << 8)
            | (Int(bytes[bytes.count - 2]) << 16) | (Int(bytes[bytes.count - 1]) << 24)
        guard isize > 0 else { return nil }
        let deflate = Array(bytes[pos..<(bytes.count - 8)])
        var dst = [UInt8](repeating: 0, count: isize)
        let written = deflate.withUnsafeBufferPointer { src -> Int in
            dst.withUnsafeMutableBufferPointer { d in
                compression_decode_buffer(d.baseAddress!, isize,
                                          src.baseAddress!, deflate.count,
                                          nil, COMPRESSION_ZLIB)
            }
        }
        guard written == isize else { return nil }
        return Data(dst)
    }
}

func fmtMin(_ m: Int) -> String {
    let v = ((m % 1440) + 1440) % 1440
    return String(format: "%02d:%02d", v / 60, v % 60)
}
func dayLabel(_ m: Int) -> String {
    switch m / 1440 { case 0: return ""; case 1: return "次日"; case 2: return "第三日"; default: return "第\(m / 1440 + 1)日" }
}
func fmtDuration(_ min: Int) -> String {
    min >= 60 ? "\(min / 60)时\(String(format: "%02d", min % 60))分" : "\(min)分"
}
