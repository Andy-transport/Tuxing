import SwiftUI

// MARK: - 交路链工具

enum RoutingChain {
    /// G692/3 -> [G692, G693]；G693 -> [G693]
    static func expand(_ code: String) -> [String] {
        let parts = code.uppercased().split(separator: "/").map(String.init)
        guard let first = parts.first else { return [code.uppercased()] }
        var result = [first]
        let prefix = String(first.prefix(while: { $0.isLetter }))
        for part in parts.dropFirst() {
            if part.allSatisfy({ $0.isNumber }), let n = Int(part) {
                // G692/3：末位替换；G694/1 -> G691
                let digits = String(first.dropFirst(prefix.count))
                if digits.count > part.count {
                    result.append(prefix + String(digits.dropLast(part.count)) + part)
                } else {
                    result.append(prefix + String(n))
                }
            } else {
                result.append(part)
            }
        }
        return result
    }

    static func contains(_ nodeCode: String, target: String) -> Bool {
        expand(nodeCode).contains(target.uppercased())
    }

    /// 从车组运用记录里挑一天的全部担当车次（收录全部，不只挂一趟）。
    /// 有目标车次时：取最近一个包含该车次的完整日；找不到返回空。
    /// 无目标时：取最近一个至少 2 趟的日子，没有则取最近一天。
    static func pickDay(_ emuSightings: [Sighting], target: String?)
        -> (day: String, nodes: [RoutingNode])? {
        let byDay = Dictionary(grouping: emuSightings) { String($0.date.prefix(10)) }
        let days = byDay.keys.sorted(by: >)
        func nodes(for day: String) -> [RoutingNode] {
            var seen = Set<String>()
            return (byDay[day] ?? []).sorted { $0.date < $1.date }.compactMap { s in
                let code = s.trainNo.uppercased()
                if code.isEmpty || seen.contains(code + s.date) { return nil }
                seen.insert(code + s.date)
                return RoutingNode(code: code, subtitle: "\(s.dateText) · \(s.emuDisplay)")
            }
        }
        if let target = target {
            for day in days {
                let dayNodes = nodes(for: day)
                if dayNodes.contains(where: { contains($0.code, target: target) }) {
                    return (day, dayNodes)
                }
            }
            return nil
        }
        for day in days where (byDay[day]?.count ?? 0) >= 2 {
            return (day, nodes(for: day))
        }
        if let day = days.first { return (day, nodes(for: day)) }
        return nil
    }

    /// 给链上每趟车取离线数据包经停时刻（本地，不联网），拿不到的跳过
    static func fetchTimetables(nodes: [RoutingNode]) async -> [String: [TrainStop]] {
        var result: [String: [TrainStop]] = [:]
        for node in nodes {
            if let stops = OfflineData.shared.timetable(code: node.code), !stops.isEmpty {
                result[node.code] = stops
            }
        }
        return result
    }
}

/// 原生绘制的交路链图：节点 + 连接线 + 箭头，当前车次高亮
struct RoutingDiagramView: View {
    var nodes: [RoutingNode]
    var highlight: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(nodes.enumerated()), id: \.offset) { index, node in
                let isCurrent = RoutingChain.contains(node.code, target: highlight)
                    && !highlight.isEmpty
                HStack(alignment: .top, spacing: 12) {
                    VStack(spacing: 0) {
                        ZStack {
                            Circle()
                                .fill(isCurrent ? Color.blue : Color(UIColor.secondarySystemGroupedBackground))
                                .frame(width: 18, height: 18)
                            Circle()
                                .stroke(Color.blue, lineWidth: 2.5)
                                .frame(width: 18, height: 18)
                        }
                        if index < nodes.count - 1 {
                            Rectangle()
                                .fill(Color.blue.opacity(0.45))
                                .frame(width: 2.5, height: 34)
                            Image(systemName: "arrowtriangle.down.fill")
                                .font(.system(size: 9))
                                .foregroundColor(Color.blue.opacity(0.6))
                                .padding(.bottom, 2)
                        }
                    }
                    .frame(width: 22)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 8) {
                            Text(node.code)
                                .font(.headline)
                                .foregroundColor(isCurrent ? .blue : .primary)
                            Chip(text: TrainType.name(for: node.code),
                                 highlighted: isCurrent)
                            if isCurrent {
                                Text("当前车次").font(.caption).foregroundColor(.blue)
                            }
                        }
                        if !node.subtitle.isEmpty {
                            Text(node.subtitle).font(.caption).foregroundColor(.secondary)
                        }
                    }
                    .padding(.bottom, index < nodes.count - 1 ? 14 : 0)
                    Spacer()
                }
            }
        }
    }
}

// MARK: - 原生时空交路图（横轴时间、纵轴车站、斜线车次）

struct TimeSpaceDiagramView: View {
    var nodes: [RoutingNode]
    var timetables: [String: [TrainStop]]
    var highlight: String

    private struct Point {
        var minutes: Int
        var station: String
        var label: String
    }
    private struct Line {
        var code: String
        var points: [Point]
        var isCurrent: Bool
    }

    private var lines: [Line] {
        nodes.compactMap { node in
            guard let stops = timetables[node.code], stops.count >= 2 else { return nil }
            var points: [Point] = []
            var dayOffset = 0
            var last = -1
            for stop in stops {
                let timeText = stop.depart != "--" ? stop.depart : stop.arrive
                guard let m = Self.minutes(timeText) else { continue }
                var value = m + dayOffset
                if value < last - 360 { dayOffset += 1440; value = m + dayOffset }
                last = value
                points.append(Point(minutes: value, station: stop.stationName,
                                    label: timeText))
            }
            guard points.count >= 2 else { return nil }
            return Line(code: node.code, points: points,
                        isCurrent: RoutingChain.contains(node.code, target: highlight)
                            && !highlight.isEmpty)
        }
    }

    private var stations: [String] {
        var result: [String] = []
        for line in lines {
            for point in line.points where !result.contains(point.station) {
                result.append(point.station)
            }
        }
        return result
    }

    static func minutes(_ text: String) -> Int? {
        let parts = text.split(separator: ":")
        guard parts.count == 2, let h = Int(parts[0]), let m = Int(parts[1]) else { return nil }
        return h * 60 + m
    }

    var body: some View {
        let allLines = lines
        let allStations = stations
        if allLines.isEmpty || allStations.isEmpty {
            Text("时刻数据没拿到，暂显示下方顺序链图。")
                .font(.caption).foregroundColor(.secondary)
        } else {
            let minMinute = max(0, (allLines.flatMap { $0.points.map(\.minutes) }.min() ?? 0) - 30)
            let maxMinute = (allLines.flatMap { $0.points.map(\.minutes) }.max() ?? 1440) + 30
            let rowHeight: CGFloat = 30
            let topPad: CGFloat = 26
            let chartHeight = topPad + CGFloat(allStations.count) * rowHeight + 8
            // Duo 展开 / iPad 宽屏：按容器宽度放大时空图利用横向空间（上限 4pt/分钟），
            // 窄屏保持原 1.6pt/分钟横向滚动
            GeometryReader { geo in
            let span = CGFloat(maxMinute - minMinute)
            let available = max(0, geo.size.width - 74)
            let pxPerMinute: CGFloat = min(4, max(1.6, available / max(span, 1)))
            let chartWidth = max(560, span * pxPerMinute)
            let x: (Int) -> CGFloat = { minutes in
                CGFloat(minutes - minMinute) * pxPerMinute
            }
            let y: (String) -> CGFloat = { station in
                topPad + CGFloat(allStations.firstIndex(of: station) ?? 0) * rowHeight + rowHeight / 2
            }
            HStack(alignment: .top, spacing: 6) {
                // 纵轴车站名（固定列）
                VStack(alignment: .trailing, spacing: 0) {
                    Color.clear.frame(height: topPad)
                    ForEach(allStations, id: \.self) { station in
                        Text(station)
                            .font(.caption2)
                            .lineLimit(1)
                            .frame(height: rowHeight, alignment: .center)
                    }
                }
                .frame(width: 68, alignment: .trailing)
                ScrollView(.horizontal, showsIndicators: true) {
                    ZStack(alignment: .topLeading) {
                        // 横轴小时格线
                        ForEach(Array(stride(from: (minMinute / 60) * 60,
                                             through: maxMinute, by: 60)), id: \.self) { hour in
                            Path { path in
                                path.move(to: CGPoint(x: x(hour), y: topPad))
                                path.addLine(to: CGPoint(x: x(hour), y: chartHeight - 4))
                            }
                            .stroke(Color.gray.opacity(0.18), lineWidth: 1)
                            Text("\((hour / 60) % 24):00")
                                .font(.caption2).foregroundColor(.secondary)
                                .position(x: x(hour) + 14, y: 10)
                        }
                        // 纵轴站线
                        ForEach(allStations, id: \.self) { station in
                            Path { path in
                                path.move(to: CGPoint(x: 0, y: y(station)))
                                path.addLine(to: CGPoint(x: chartWidth, y: y(station)))
                            }
                            .stroke(Color.gray.opacity(0.18), lineWidth: 1)
                        }
                        // 车次斜线
                        ForEach(Array(allLines.enumerated()), id: \.offset) { _, line in
                            Path { path in
                                for (i, point) in line.points.enumerated() {
                                    let p = CGPoint(x: x(point.minutes), y: y(point.station))
                                    if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
                                }
                            }
                            .stroke(line.isCurrent ? Color.blue : Color.gray,
                                    lineWidth: line.isCurrent ? 3 : 1.6)
                            if let first = line.points.first, let last = line.points.last {
                                Text("\(line.code) \(first.label)")
                                    .font(.caption2).bold()
                                    .foregroundColor(line.isCurrent ? .blue : .primary)
                                    .position(x: x(first.minutes) + 34, y: y(first.station) - 10)
                                Text(last.label)
                                    .font(.caption2)
                                    .foregroundColor(line.isCurrent ? .blue : .secondary)
                                    .position(x: x(last.minutes) + 16, y: y(last.station) - 10)
                            }
                        }
                    }
                    .frame(width: chartWidth, height: chartHeight, alignment: .topLeading)
                }
            }
            }
            .frame(height: chartHeight)
            let missing = nodes.filter { timetables[$0.code] == nil }.map(\.code)
            if !missing.isEmpty {
                Text("没拿到时刻、未画进时空图：\(missing.joined(separator: "、"))（链图里仍收录）")
                    .font(.caption2).foregroundColor(.secondary)
            }
        }
    }
}

// MARK: - 交路区

/// 某车次的交路区：运用记录（联网）+ 原生时空交路图 + 顺序链图
struct RoutingSectionView: View {
    var trainCode: String
    @State private var sightings: [Sighting] = []
    @State private var chain: [RoutingNode] = []
    @State private var chainDay: String? = nil
    @State private var timetables: [String: [TrainStop]] = [:]
    @State private var loading = true
    @State private var errorText: String? = nil
    @State private var cachedAt: Date? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("交路与运用").font(.headline)
            if let cachedAt = cachedAt {
                Text("离线缓存 · \(OfflineCache.updatedText(cachedAt)) · 交路仅供参考")
                    .font(.caption).bold().foregroundColor(.orange)
            }
            if loading {
                HStack { ProgressView(); Text("正在查询交路…").foregroundColor(.secondary) }
            } else if let errorText = errorText {
                Text(errorText).font(.subheadline).foregroundColor(.secondary)
            } else {
                if let latest = sightings.first {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 10) {
                            EmuIconView(model: latest.modelName)
                            Text("车型：\(latest.modelName)").bold()
                        }
                        Text("最近担当车组：\(latest.emuDisplay)（\(latest.dateText)）")
                            .font(.subheadline).foregroundColor(.secondary)
                    }
                } else {
                    Text("暂未收录该车次的运用记录")
                        .font(.subheadline).foregroundColor(.secondary)
                }

                if chain.isEmpty {
                    if !sightings.isEmpty {
                        Text("运用记录里没找到包含 \(trainCode) 的完整一天担当顺序，不硬凑链图。")
                            .font(.caption).foregroundColor(.secondary)
                    }
                } else {
                    Divider()
                    HStack(alignment: .firstTextBaseline) {
                        Text("交路图").font(.subheadline).bold()
                        Spacer()
                        Text("共 \(chain.count) 趟").font(.caption).foregroundColor(.secondary)
                    }
                    Text("数据：运用记录（联网）+ 离线时刻表；图为本机原生绘制，横轴时间、纵轴车站。")
                        .font(.caption2).foregroundColor(.secondary)
                    TimeSpaceDiagramView(nodes: chain, timetables: timetables,
                                         highlight: trainCode)
                        .padding(10)
                        .ttInnerCard(cornerRadius: 12)

                    Divider()
                    Text("同一交路全部车次\(chainDay.map { "（\($0)）" } ?? "")")
                        .font(.subheadline).bold()
                    RoutingDiagramView(nodes: chain, highlight: trainCode)
                        .padding(12)
                        .ttInnerCard(cornerRadius: 12)
                    Text("顺序来自运用记录，原生绘制；完整交路以上方交路图为准。")
                        .font(.caption2).foregroundColor(.secondary)
                }

                if sightings.count > 1 {
                    Divider()
                    Text("近期担当记录").font(.subheadline).bold()
                    ForEach(Array(sightings.prefix(10))) { s in
                        HStack {
                            Text(s.dateText).font(.caption).foregroundColor(.secondary)
                            Spacer()
                            Text(s.emuDisplay).font(.subheadline)
                        }
                    }
                }
            }
        }
        .padding()
        .ttSolidCard()
        .task(id: trainCode) { await load() }
    }

    private func load() async {
        loading = true
        errorText = nil
        cachedAt = nil
        let cacheKey = "train-\(trainCode.uppercased())"
        do {
            sightings = try await RailService.shared.sightings(train: trainCode)
            chain = []
            chainDay = nil
            timetables = [:]
            if let latest = sightings.first,
               let emuSightings = try? await RailService.shared.sightings(emu: latest.emuNo),
               let picked = RoutingChain.pickDay(emuSightings, target: trainCode) {
                chain = picked.nodes
                chainDay = picked.day
                timetables = await RoutingChain.fetchTimetables(nodes: chain)
            }
            OfflineCache.saveRouting(key: cacheKey, sightings: sightings, chain: chain,
                                     timetables: timetables)
        } catch {
            if let cache = OfflineCache.loadRouting(key: cacheKey) {
                sightings = cache.sightings
                chain = cache.chain
                timetables = cache.timetables
                cachedAt = cache.savedAt
            } else {
                errorText = "交路查询失败：\(error.localizedDescription)（还没有离线缓存，在线查过一次后断网也能看）"
            }
        }
        loading = false
    }
}

// MARK: - 交路查询页

struct RoutingQueryView: View {
    @State private var input = ""
    @State private var queriedCode: String? = nil
    @State private var emuSightings: [Sighting] = []
    @State private var emuChain: [RoutingNode] = []
    @State private var emuChainDay: String? = nil
    @State private var emuTimetables: [String: [TrainStop]] = [:]
    @State private var emuError: String? = nil
    @State private var emuLoading = false
    @State private var emuCachedAt: Date? = nil
    @State private var favorites: [String] = OfflineCache.favorites()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("输入车次号查交路，或车组号查运用")
                            .font(.subheadline).foregroundColor(.secondary)
                        HStack {
                            TextField("如 G1 或 CRH2A2001", text: $input)
                                .padding(.horizontal, 12).padding(.vertical, 10)
                                .ttInnerCard(cornerRadius: 12)
                                .autocapitalization(.allCharacters)
                                .disableAutocorrection(true)
                                .submitLabel(.search)
                                .onSubmit { query() }
                            Button("查询") { query() }
                                .ttProminentButton()
                                .disabled(input.trimmingCharacters(in: .whitespaces).isEmpty)
                            Button {
                                let code = input.trimmingCharacters(in: .whitespaces).uppercased()
                                if !code.isEmpty {
                                    OfflineCache.toggleFavorite(code)
                                    favorites = OfflineCache.favorites()
                                }
                            } label: {
                                Image(systemName: OfflineCache.isFavorite(input.trimmingCharacters(in: .whitespaces))
                                      ? "star.fill" : "star")
                            }
                            .ttGlassCircleButton()
                        }
                        Text("车组号可精确查（如 CRH2A2001），也可只输车型模糊查系列（如 CRH2A）。")
                            .font(.caption2).foregroundColor(.secondary)
                        if !favorites.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(favorites, id: \.self) { fav in
                                        Button {
                                            input = fav
                                            query()
                                        } label: {
                                            Chip(text: "★ " + fav)
                                        }
                                        .buttonStyle(.plain)
                                        .contextMenu {
                                            Button(role: .destructive) {
                                                OfflineCache.toggleFavorite(fav)
                                                favorites = OfflineCache.favorites()
                                            } label: { Label("取消收藏", systemImage: "star.slash") }
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .padding()
                    .ttSolidCard()

                    if let code = queriedCode {
                        RoutingSectionView(trainCode: code)
                    }
                    if emuLoading {
                        HStack { ProgressView(); Text("正在查询车组运用…").foregroundColor(.secondary) }
                    } else if let emuError = emuError {
                        Text(emuError).foregroundColor(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(16)
                            .ttSolidCard()
                    } else if !emuSightings.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            if let emuCachedAt = emuCachedAt {
                                Text("离线缓存 · \(OfflineCache.updatedText(emuCachedAt)) · 运用仅供参考")
                                    .font(.caption).bold().foregroundColor(.orange)
                            }
                            if let first = emuSightings.first {
                                HStack(spacing: 10) {
                                    EmuIconView(model: first.modelName, width: 72)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("\(first.emuDisplay)").font(.title3).bold()
                                        Text("车型：\(first.modelName)")
                                            .font(.subheadline).foregroundColor(.secondary)
                                    }
                                }
                            }
                            let seriesEmus = Array(Set(emuSightings.map(\.emuDisplay))).sorted()
                            if seriesEmus.count > 1 {
                                Text("该系列共 \(seriesEmus.count) 组有记录：\(seriesEmus.prefix(12).joined(separator: "、"))\(seriesEmus.count > 12 ? " 等" : "")")
                                    .font(.caption).foregroundColor(.secondary)
                            }
                            if !emuChain.isEmpty {
                                Divider()
                                HStack(alignment: .firstTextBaseline) {
                                    Text("交路图").font(.subheadline).bold()
                                    Spacer()
                                    Text("共 \(emuChain.count) 趟").font(.caption).foregroundColor(.secondary)
                                }
                                Text("数据：运用记录（联网）+ 离线时刻表；图为本机原生绘制，横轴时间、纵轴车站。")
                                    .font(.caption2).foregroundColor(.secondary)
                                TimeSpaceDiagramView(nodes: emuChain,
                                                     timetables: emuTimetables,
                                                     highlight: "")
                                    .padding(10)
                                    .ttInnerCard(cornerRadius: 12)
                                Text("同一交路全部车次\(emuChainDay.map { "（\($0)）" } ?? "")")
                                    .font(.subheadline).bold()
                                RoutingDiagramView(nodes: emuChain, highlight: "")
                                    .padding(12)
                                    .ttInnerCard(cornerRadius: 12)
                                Text("顺序来自运用记录，原生绘制；完整交路以上方交路图为准。")
                                    .font(.caption2).foregroundColor(.secondary)
                            }
                            Divider()
                            Text("近期担当车次").font(.subheadline).bold()
                            ForEach(Array(emuSightings.prefix(15))) { s in
                                HStack {
                                    Text(s.dateText).font(.caption).foregroundColor(.secondary)
                                    Spacer()
                                    Text(s.trainNo).font(.subheadline)
                                }
                            }
                        }
                        .padding()
                        .ttSolidCard()
                    }
                }
                .padding()
                .ttReadableWidth(1180)
            }
            .ttPageBackground()
            .navigationTitle("交路")
        }
    }

    private func query() {
        let raw = input.trimmingCharacters(in: .whitespaces).uppercased()
        if raw.isEmpty { return }
        emuSightings = []; emuChain = []; emuChainDay = nil; emuTimetables = [:]
        emuError = nil; queriedCode = nil; emuCachedAt = nil
        let isTrain = raw.range(of: "^[A-Z][0-9]{1,4}$", options: .regularExpression) != nil
            || raw.range(of: "^[0-9]{3,5}$", options: .regularExpression) != nil
        if isTrain {
            queriedCode = raw
        } else {
            emuLoading = true
            Task {
                let cacheKey = "emu-" + raw.replacingOccurrences(of: "-", with: "")
                    .replacingOccurrences(of: " ", with: "")
                do {
                    let result = try await RailService.shared.sightings(emu: raw)
                    emuSightings = result
                    if result.isEmpty {
                        emuError = "暂未收录该车组，检查车组号是否完整（如 CRH2A2001）"
                    } else if let picked = RoutingChain.pickDay(result, target: nil) {
                        emuChain = picked.nodes
                        emuChainDay = picked.day
                        emuTimetables = await RoutingChain.fetchTimetables(nodes: emuChain)
                    }
                    if !result.isEmpty {
                        OfflineCache.saveRouting(key: cacheKey, sightings: result,
                                                 chain: emuChain, timetables: emuTimetables)
                    }
                } catch {
                    if let cache = OfflineCache.loadRouting(key: cacheKey) {
                        emuSightings = cache.sightings
                        emuChain = cache.chain
                        emuTimetables = cache.timetables
                        emuCachedAt = cache.savedAt
                    } else {
                        emuError = "查询失败：\(error.localizedDescription)（还没有离线缓存，在线查过一次后断网也能看）"
                    }
                }
                emuLoading = false
            }
        }
    }
}

// MARK: - 关于页

struct AboutView: View {
    private var pack: OfflineData { OfflineData.shared }
    var body: some View {
        NavigationStack {
            List {
                Section("途行 TrackGo") {
                    Text("离线列车时刻查询、调图对比，动车组交路与运用查询。")
                    Text("仅查询，不售票；购票请前往12306官方渠道。")
                        .foregroundColor(.secondary)
                }
                .listRowBackground(Color(UIColor.secondarySystemGroupedBackground))
                Section("离线时刻表") {
                    Text("车次与调图对比完全离线，使用预置数据包 \(pack.feedVersion)，覆盖 \(pack.feedStartText) 至 \(pack.feedEndText)，共 \(pack.trainCount) 趟、\(pack.stationCount) 站。图定时刻，临客加开、停运与晚点不在内。")
                        .foregroundColor(.secondary)
                    Text("离线时刻数据：wensimehrp/chinese-railway-gtfs，CC BY 4.0，已做格式转换")
                        .font(.caption).foregroundColor(.secondary)
                }
                .listRowBackground(Color(UIColor.secondarySystemGroupedBackground))
                Section("交路") {
                    Text("交路与运用为联网查询，结果会存到本机，断网时显示上次缓存并标注更新时间。")
                        .foregroundColor(.secondary)
                }
                .listRowBackground(Color(UIColor.secondarySystemGroupedBackground))
                Section("声明") {
                    Text("本应用为非官方工具，与中国国家铁路集团及12306无隶属关系。查询结果仅供参考，出行请以车站公告和12306为准。")
                        .foregroundColor(.secondary)
                }
                .listRowBackground(Color(UIColor.secondarySystemGroupedBackground))
                Section("版本") {
                    HStack { Text("版本"); Spacer(); Text("1.0.0 (16)").foregroundColor(.secondary) }
                }
                .listRowBackground(Color(UIColor.secondarySystemGroupedBackground))
            }
            .scrollContentBackground(.hidden)
            .ttReadableWidth(860)
            .ttPageBackground()
            .navigationTitle("关于")
        }
    }
}
