import SwiftUI

// MARK: - 样式：大面积实色卡片，只留小控件用系统液态玻璃
// 卡片实色底（浅色白 / 深色深灰）；玻璃只保留：筛选胶囊、查询主按钮、
// 交换/收藏圆钮、重置/展开小按钮，底栏为系统原生。
extension View {
    // Page background like iOS Settings: systemGroupedBackground (light #F2F2F7 / dark black)
    func ttPageBackground() -> some View {
        self.background(Color(UIColor.systemGroupedBackground).ignoresSafeArea())
    }
    // Duo 展开 / iPad 宽屏：内容限宽居中，避免单列全宽拉长；折叠外屏与 iPhone 不受影响
    // Duo 规范：左侧安全距离 20pt（容器已有 16 padding，此处补 4），
    // 右侧 84pt 控制栏/状态栏区由系统安全区自动避让，内容不进入
    func ttReadableWidth(_ maxWidth: CGFloat = 980) -> some View {
        self.padding(.leading, 4)
            .frame(maxWidth: maxWidth)
            .frame(maxWidth: .infinity)
    }

    // 实色底卡片（不用液态玻璃）：浅色白、深色深灰，带系统分隔线细边
    func ttSolidCard(cornerRadius: CGFloat = 14) -> some View {
        self.background(Color(UIColor.secondarySystemGroupedBackground),
                        in: RoundedRectangle(cornerRadius: cornerRadius))
    }

    // 卡内控件实色底（站名钮/日期行/输入框/图容器）：浅灰 / 深灰，与外卡区分
    func ttInnerCard(cornerRadius: CGFloat = 12) -> some View {
        self.background(Color(UIColor.tertiarySystemGroupedBackground),
                        in: RoundedRectangle(cornerRadius: cornerRadius))
    }

    @ViewBuilder
    func ttGlassChip(highlighted: Bool) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular.tint(highlighted ? Color.blue : Color.blue.opacity(0.35)),
                             in: Capsule())
        } else {
            self.background(highlighted ? Color.blue : Color.blue.opacity(0.12),
                            in: Capsule())
        }
    }

    @ViewBuilder
    func ttProminentButton() -> some View {
        if #available(iOS 26.0, *) {
            self.buttonStyle(.glassProminent)
        } else {
            self.buttonStyle(.borderedProminent)
        }
    }

    @ViewBuilder
    func ttGlassButton() -> some View {
        if #available(iOS 26.0, *) {
            self.buttonStyle(.glass)
        } else {
            self.buttonStyle(.bordered)
        }
    }

    @ViewBuilder
    func ttGlassCircleButton() -> some View {
        if #available(iOS 26.0, *) {
            self.buttonStyle(.glass).buttonBorderShape(.circle)
        } else if #available(iOS 17.0, *) {
            self.buttonStyle(.bordered).buttonBorderShape(.circle)
        } else {
            self.buttonStyle(.bordered)
        }
    }
}

struct Chip: View {
    var text: String
    var highlighted: Bool = false
    var body: some View {
        Text(text)
            .font(.caption)
            .foregroundColor(highlighted ? .white : .primary)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .ttGlassChip(highlighted: highlighted)
    }
}

// MARK: - 车次查询（完全离线）

enum TrainRoute: Hashable {
    case results(from: Station, to: Station, date: Date)
    case detail(result: TrainResult, from: Station, to: Station, date: Date)
    case compare(from: Station, to: Station)
    case compareResults(from: Station, to: Station, before: Date, after: Date, trainCode: String?)
}

struct TrainQueryView: View {
    @State private var from = Station(name: "锦州北", code: "JFT", pinyin: "", abbr: "")
    @State private var to = Station(name: "北京朝阳", code: "IFP", pinyin: "", abbr: "")
    @State private var date = Date()
    @State private var path: [TrainRoute] = []
    @State private var pickingFrom = false
    @State private var pickingTo = false
    @State private var trainCodeInput = ""
    @State private var trainCodeMessage: String?

    private var pack: OfflineData { OfflineData.shared }
    private var dateInPack: Bool { pack.dayOffset(for: date) != nil }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 16, alignment: .top)], spacing: 16) {
                    VStack(spacing: 12) {
                        HStack(alignment: .center, spacing: 10) {
                            stationButton(title: "出发站", station: from) { pickingFrom = true }
                            Button {
                                swap(&from, &to)
                            } label: {
                                Image(systemName: "arrow.left.arrow.right")
                            }
                            .ttGlassCircleButton()
                            stationButton(title: "到达站", station: to) { pickingTo = true }
                        }
                        HStack {
                            Text("出发日期").foregroundColor(.secondary)
                            Spacer()
                            DatePicker("", selection: $date, displayedComponents: .date)
                                .labelsHidden()
                        }
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .ttInnerCard(cornerRadius: 12)
                        if !dateInPack {
                            Text("所选日期不在离线数据包覆盖期（\(pack.feedStartText) 至 \(pack.feedEndText)）内，该日期无开行数据。")
                                .font(.caption).foregroundColor(.orange)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        Button {
                            path.append(.results(from: from, to: to, date: date))
                        } label: {
                            Text("查询车次").frame(maxWidth: .infinity).padding(.vertical, 6)
                        }
                        .ttProminentButton()
                    }
                    .padding()
                    .ttSolidCard()

                    trainCodeCard

                    Button {
                        path.append(.compare(from: from, to: to))
                    } label: {
                        HStack {
                            Image(systemName: "arrow.left.arrow.right.circle")
                            VStack(alignment: .leading, spacing: 2) {
                                Text("调图对比").bold().foregroundColor(.primary)
                                Text("对比两个日期的车次变化（离线）")
                                    .font(.caption).foregroundColor(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").foregroundColor(.secondary)
                        }
                        .padding()
                        .ttSolidCard()
                    }
                    .buttonStyle(.plain)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("离线时刻表").font(.subheadline).bold()
                        Text("数据包 \(pack.feedVersion) · 覆盖 \(pack.feedStartText) 至 \(pack.feedEndText) · \(pack.trainCount) 趟 / \(pack.stationCount) 站。图定时刻，完全离线查询；临客加开、停运与晚点不在内，出行请以车站公告为准。仅查询，不售票。")
                            .font(.caption).foregroundColor(.secondary)
                        if let err = pack.loadError {
                            Text(err).font(.caption).foregroundColor(.red)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .ttSolidCard()
                }
                .padding()
                .ttReadableWidth()
            }
            .ttPageBackground()
            .navigationTitle("车次")
            .navigationDestination(for: TrainRoute.self) { route in
                switch route {
                case .results(let f, let t, let d):
                    TrainResultsView(from: f, to: t, date: d) { result, rf, rt in
                        path.append(.detail(result: result, from: rf, to: rt, date: d))
                    }
                case .detail(let result, let f, let t, let d):
                    TrainDetailView(result: result, from: f, to: t, date: d)
                case .compare(let f, let t):
                    CompareView(from: f, to: t) { before, after, code in
                        path.append(.compareResults(from: f, to: t, before: before, after: after, trainCode: code))
                    }
                case .compareResults(let f, let t, let b, let a, let code):
                    CompareResultsView(from: f, to: t, before: b, after: a, trainCode: code) { result, rf, rt, d in
                        path.append(.detail(result: result, from: rf, to: rt, date: d))
                    }
                }
            }
            .onAppear { consumeMapPendingStation() }
            .onReceive(NotificationCenter.default.publisher(for: .ttMapSetStation)) { _ in
                consumeMapPendingStation()
            }
            .sheet(isPresented: $pickingFrom) {
                StationPickerView(title: "选择出发站") { from = $0; pickingFrom = false }
            }
            .sheet(isPresented: $pickingTo) {
                StationPickerView(title: "选择到达站") { to = $0; pickingTo = false }
            }
        }
    }

    private func consumeMapPendingStation() {
        let defaults = UserDefaults.standard
        if let name = defaults.string(forKey: "mapPendingFromName"),
           let code = defaults.string(forKey: "mapPendingFromCode") {
            from = Station(name: name, code: code, pinyin: "", abbr: "")
            defaults.removeObject(forKey: "mapPendingFromName")
            defaults.removeObject(forKey: "mapPendingFromCode")
        }
        if let name = defaults.string(forKey: "mapPendingToName"),
           let code = defaults.string(forKey: "mapPendingToCode") {
            to = Station(name: name, code: code, pinyin: "", abbr: "")
            defaults.removeObject(forKey: "mapPendingToName")
            defaults.removeObject(forKey: "mapPendingToCode")
        }
    }

    private func stationButton(title: String, station: Station, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.caption).foregroundColor(.secondary)
                Text(station.name).font(.title3).bold().foregroundColor(.primary)
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12).padding(.vertical, 10)
            .ttInnerCard(cornerRadius: 12)
        }
        .buttonStyle(.plain)
    }

    // MARK: 按车次号查询（离线包）
    private var trainCodeCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("按车次号查询").bold()
            HStack(spacing: 10) {
                TextField("输入车次号，如 G21", text: $trainCodeInput)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .onSubmit { submitTrainCode() }
                    .onChange(of: trainCodeInput) { newValue in
                        let up = OfflineData.normalizedTrainCode(newValue)
                        if up != newValue { trainCodeInput = up }
                        trainCodeMessage = nil
                    }
                    .padding(.horizontal, 12).padding(.vertical, 10)
                    .ttInnerCard(cornerRadius: 12)
                Button {
                    submitTrainCode()
                } label: {
                    Text("查询").padding(.horizontal, 8).padding(.vertical, 6)
                }
                .ttProminentButton()
            }
            if let msg = trainCodeMessage {
                Text(msg).font(.caption).foregroundColor(.orange)
            }
            trainCodeCandidates
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .ttSolidCard()
    }

    @ViewBuilder
    private var trainCodeCandidates: some View {
        let q = OfflineData.normalizedTrainCode(trainCodeInput)
        if q.count >= 2 {
            let candidates = pack.searchTrains(q, limit: 8)
            let total = pack.searchTrainCount(q)
            if candidates.isEmpty {
                Text("离线包无此车次：\(q)。数据包覆盖 \(pack.feedStartText) 至 \(pack.feedEndText)，共 \(pack.trainCount) 趟，查不到不等于现实中没有这趟车。")
                    .font(.caption).foregroundColor(.secondary)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(candidates) { train in
                        Button { openTrain(train) } label: {
                            HStack(spacing: 8) {
                                Text(train.code).bold().foregroundColor(.primary)
                                Chip(text: train.typeName)
                                Spacer()
                                Text("\(train.fromName) → \(train.toName)")
                                    .font(.caption).foregroundColor(.secondary)
                                    .lineLimit(1)
                            }
                            .padding(.vertical, 8)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        if train.code != candidates.last?.code {
                            Divider()
                        }
                    }
                    if total > candidates.count {
                        Text("共 \(total) 趟以 \(q) 开头，继续输入可缩小范围。")
                            .font(.caption2).foregroundColor(.secondary)
                            .padding(.top, 4)
                    }
                }
            }
        }
    }

    private func submitTrainCode() {
        let q = OfflineData.normalizedTrainCode(trainCodeInput)
        guard !q.isEmpty else {
            trainCodeMessage = "先输入车次号，如 G21。"
            return
        }
        if let train = pack.train(code: q) {
            openTrain(train)
        } else if pack.searchTrainCount(q) > 0 {
            trainCodeMessage = "没有正好是 \(q) 的车次，下面是相近候选，点一趟查看。"
        } else {
            trainCodeMessage = "离线包无此车次：\(q)。"
        }
    }

    private func openTrain(_ train: OfflineTrain) {
        guard let result = pack.fullResult(for: train),
              let f = pack.station(named: train.fromName),
              let t = pack.station(named: train.toName) else {
            trainCodeMessage = "离线包中 \(train.code) 的停站数据不完整，无法打开详情。"
            return
        }
        trainCodeMessage = nil
        path.append(.detail(result: result, from: f, to: t, date: date))
    }
}

// MARK: - 二级结果页

struct TrainResultsView: View {
    var from: Station
    var to: Station
    var date: Date
    var onSelect: (TrainResult, Station, Station) -> Void
    @State private var filter = "全部"
    @State private var showAlternatives = false

    private var all: [TrainResult] { OfflineData.shared.query(from: from, to: to, date: date) }
    private var shown: [TrainResult] {
        filter == "全部" ? all : all.filter { $0.train.prefix == filter }
    }
    // 同城其他站替代（站名城市前缀推断，实际发到站逐趟标明）
    private var alternatives: [OfflineData.SameCityAlternative] {
        let list = OfflineData.shared.sameCityAlternatives(from: from, to: to, date: date)
        return filter == "全部" ? list : list.filter { $0.result.train.prefix == filter }
    }
    private var inPack: Bool { OfflineData.shared.dayOffset(for: date) != nil }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                filterBar
                if !inPack {
                    emptyCard(title: "日期超出数据包覆盖期",
                              message: "离线数据包覆盖 \(OfflineData.shared.feedStartText) 至 \(OfflineData.shared.feedEndText)，\(OfflineCache.dayText(date)) 无开行数据。")
                } else if all.isEmpty {
                    emptyCard(title: "当天没有直达车次",
                              message: "\(from.name) → \(to.name) 在 \(OfflineCache.dayText(date)) 的离线时刻表中没有直达车次（可能该日不开行，或需中转换乘）。")
                } else if shown.isEmpty {
                    VStack(spacing: 8) {
                        Text("当前筛选下没有车次").bold()
                        Text("当天共 \(all.count) 趟，筛选为「\(filter)」后为 0 趟。")
                            .font(.caption).foregroundColor(.secondary)
                        Button("重置筛选") { filter = "全部" }.ttGlassButton()
                    }
                    .frame(maxWidth: .infinity)
                    .padding(16)
                    .ttSolidCard()
                } else {
                    Text("共 \(shown.count) 趟 · 离线图定时刻")
                        .font(.caption).foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 12, alignment: .top)], spacing: 12) {
                        ForEach(shown) { result in
                            Button { onSelect(result, from, to) } label: {
                                TrainRowView(result: result, fromName: from.name, toName: to.name)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                if inPack {
                    alternativesSection(directEmpty: all.isEmpty)
                }
            }
            .padding()
            .ttReadableWidth(1180)
        }
        .ttPageBackground()
        .navigationTitle("\(from.name) → \(to.name)")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func alternativesSection(directEmpty: Bool) -> some View {
        let alts = alternatives
        if !alts.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Text(directEmpty ? "同城其他站有车" : "同城其他站补充")
                        .font(.subheadline).bold()
                    Spacer()
                    Text("\(alts.count) 趟").font(.caption).foregroundColor(.secondary)
                    if !directEmpty {
                        Button(showAlternatives ? "收起" : "展开") { showAlternatives.toggle() }
                            .ttGlassButton()
                    }
                }
                Text("按站名城市前缀推断同城站组合（如锦州地区站 × 北京地区站），每趟实际出发/到达站见卡片，请确认车站再出行。")
                    .font(.caption2).foregroundColor(.secondary)
                if directEmpty || showAlternatives {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 12, alignment: .top)], spacing: 12) {
                        ForEach(alts) { alt in
                            Button { onSelect(alt.result, alt.from, alt.to) } label: {
                                TrainRowView(result: alt.result, fromName: alt.from.name, toName: alt.to.name)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .ttSolidCard()
        } else if directEmpty {
            Text("同城其他站组合在当天也没有直达车次（离线时刻表）。")
                .font(.caption).foregroundColor(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(["全部"] + TrainType.filterPrefixes, id: \.self) { f in
                    Button { filter = f } label: {
                        Chip(text: f == "全部" ? "全部" : "\(f) \(TrainType.name(for: f + "1"))",
                             highlighted: filter == f)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 2)
        }
    }

    private func emptyCard(title: String, message: String) -> some View {
        VStack(spacing: 8) {
            Text(title).bold()
            Text(message).font(.caption).foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(16)
        .ttSolidCard()
    }
}

struct TrainRowView: View {
    var result: TrainResult
    var fromName: String
    var toName: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(result.train.code).font(.headline).foregroundColor(.primary)
                Chip(text: result.train.typeName)
                Spacer()
                Text(fmtDuration(result.durationMin))
                    .font(.caption).foregroundColor(.secondary)
            }
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(fmtMin(result.departMin)).font(.title3).bold().foregroundColor(.primary)
                    Text(fromName).font(.caption).foregroundColor(.secondary)
                }
                Image(systemName: "arrow.right").foregroundColor(.secondary)
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 4) {
                        Text(fmtMin(result.arriveMin)).font(.title3).bold().foregroundColor(.primary)
                        let dl = dayLabel(result.arriveMin)
                        if !dl.isEmpty {
                            Text(dl).font(.caption2).foregroundColor(.orange)
                        }
                    }
                    Text(toName).font(.caption).foregroundColor(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 1) {
                    Text("\(result.train.fromName) → \(result.train.toName)")
                        .font(.caption).foregroundColor(.secondary)
                    if result.train.onlyFirstLast {
                        Text("仅首末站时刻").font(.caption2).foregroundColor(.orange)
                    }
                }
            }
        }
        .padding(12)
        .ttSolidCard(cornerRadius: 12)
    }
}

// MARK: - 站名搜索（包内站表，离线）

struct StationPickerView: View {
    var title: String
    var onPick: (Station) -> Void
    @State private var keyword = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(OfflineData.shared.searchStations(keyword)) { station in
                Button {
                    onPick(station)
                } label: {
                    HStack {
                        Text(station.name).foregroundColor(.primary)
                        Spacer()
                        Text(station.code).font(.caption).foregroundColor(.secondary)
                    }
                }
                .listRowBackground(Color(UIColor.secondarySystemGroupedBackground))
            }
            .scrollContentBackground(.hidden)
            .searchable(text: $keyword, prompt: "站名或电报码")
            .ttPageBackground()
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
        }
    }
}

// MARK: - 三级详情页

struct TrainDetailView: View {
    var result: TrainResult
    var from: Station
    var to: Station
    var date: Date

    private var train: OfflineTrain { result.train }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Text(train.code).font(.title2).bold()
                        Chip(text: train.typeName)
                        Spacer()
                        Text(OfflineCache.dayText(date))
                            .font(.caption).foregroundColor(.secondary)
                    }
                    Text("\(train.fromName) → \(train.toName) · \(from.name) \(fmtMin(result.departMin)) 发，\(to.name) \(fmtMin(result.arriveMin))\(dayLabel(result.arriveMin)) 到 · 历时 \(fmtDuration(result.durationMin))")
                        .font(.subheadline).foregroundColor(.secondary)
                    if OfflineData.shared.dayOffset(for: date) == nil {
                        Text("所选日期不在离线数据包覆盖期（\(OfflineData.shared.feedStartText) 至 \(OfflineData.shared.feedEndText)）内，时刻为图定时刻。")
                            .font(.caption).foregroundColor(.orange)
                    } else if !OfflineData.shared.runs(train, on: date) {
                        Text("该车次在所选日期不开行（离线开行日历），下方为图定时刻。")
                            .font(.caption).foregroundColor(.orange)
                    }
                    Text("离线图定时刻，仅查询不售票；出行请以车站公告为准。")
                    Button {
                        UserDefaults.standard.set(train.code, forKey: "mapPendingTrainCode")
                        NotificationCenter.default.post(name: .ttMapShowTrain, object: nil)
                    } label: {
                        Label("在地图查看", systemImage: "mappin.and.ellipse")
                            .padding(.horizontal, 10).padding(.vertical, 4)
                    }
                    .ttGlassButton()
                        .font(.caption2).foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .ttSolidCard()

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 16, alignment: .top)], spacing: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("停站时刻").font(.headline)
                    if train.onlyFirstLast {
                        Text("该车次在离线数据包中只有始发与终到站记录，中间站时刻缺失，不做补造；查不到中间站不等于不停靠。")
                            .font(.caption).foregroundColor(.orange)
                    }
                    ForEach(Array(train.stops.enumerated()), id: \.offset) { _, stop in
                        let name = OfflineData.shared.stationName(stop.stationIdx)
                        let inSegment = stop.departMin >= result.departMin
                            && stop.arriveMin <= result.arriveMin
                        HStack(spacing: 10) {
                            Circle()
                                .fill(name == from.name || name == to.name ? Color.blue
                                      : (inSegment ? Color.blue.opacity(0.5) : Color.gray.opacity(0.4)))
                                .frame(width: 8, height: 8)
                            Text(name)
                                .bold(name == from.name || name == to.name)
                                .foregroundColor(inSegment ? .primary : .secondary)
                            Spacer()
                            Text("到 \(fmtMin(stop.arriveMin))\(dayLabel(stop.arriveMin))")
                                .font(.caption).foregroundColor(.secondary)
                            Text("发 \(fmtMin(stop.departMin))\(dayLabel(stop.departMin))")
                                .font(.caption).foregroundColor(.secondary)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .ttSolidCard()

                RoutingSectionView(trainCode: train.code)
                }
            }
            .padding()
            .ttReadableWidth(1180)
        }
        .ttPageBackground()
        .navigationTitle(train.code)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - 调图对比（离线）

struct CompareView: View {
    @State var from: Station
    @State var to: Station
    var onCompare: (Date, Date, String?) -> Void
    @State private var before = Date()
    @State private var after = Date().addingTimeInterval(7 * 86400)
    @State private var pickingFrom = false
    @State private var pickingTo = false
    @State private var trainCodeInput = ""
    @State private var trainCodeMessage: String?

    private var pack: OfflineData { OfflineData.shared }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 12) {
                    HStack(alignment: .center, spacing: 10) {
                        stationButton(title: "出发站", station: from) { pickingFrom = true }
                        Button { swap(&from, &to) } label: {
                            Image(systemName: "arrow.left.arrow.right")
                        }
                        .ttGlassCircleButton()
                        stationButton(title: "到达站", station: to) { pickingTo = true }
                    }
                    dateRow(title: "调图前", date: $before)
                    dateRow(title: "调图后", date: $after)
                    trainCodeField
                    Text("离线数据包覆盖 \(pack.feedStartText) 至 \(pack.feedEndText)。同一数据包内各车次时刻不变，对比差异主要来自两个日期的开行日不同（新增/取消为该日开行与否）。填车次号则只对比这一趟，不填按出发/到达站对比。")
                        .font(.caption).foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button {
                        submitCompare()
                    } label: {
                        Text("开始对比").frame(maxWidth: .infinity).padding(.vertical, 6)
                    }
                    .ttProminentButton()
                }
                .padding()
                .ttSolidCard()
            }
            .padding()
            .ttReadableWidth(860)
        }
        .ttPageBackground()
        .navigationTitle("调图对比")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $pickingFrom) {
            StationPickerView(title: "选择出发站") { from = $0; pickingFrom = false }
        }
        .sheet(isPresented: $pickingTo) {
            StationPickerView(title: "选择到达站") { to = $0; pickingTo = false }
        }
    }

    // 可选车次号：填了只对比这一趟，不填保持站到站对比
    private var trainCodeField: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Text("车次号（可选）").foregroundColor(.secondary)
                TextField("如 G21，不填按站对比", text: $trainCodeInput)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .onSubmit { submitCompare() }
                    .onChange(of: trainCodeInput) { newValue in
                        let up = OfflineData.normalizedTrainCode(newValue)
                        if up != newValue { trainCodeInput = up }
                        trainCodeMessage = nil
                    }
                    .multilineTextAlignment(.trailing)
            }
            .padding(.horizontal, 12).padding(.vertical, 10)
            .ttInnerCard(cornerRadius: 12)
            if let msg = trainCodeMessage {
                Text(msg).font(.caption).foregroundColor(.orange)
            }
            let q = OfflineData.normalizedTrainCode(trainCodeInput)
            if q.count >= 2 && pack.train(code: q) == nil {
                let candidates = pack.searchTrains(q, limit: 5)
                if candidates.isEmpty {
                    Text("离线包无此车次：\(q)。")
                        .font(.caption).foregroundColor(.secondary)
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(candidates) { train in
                            Button { trainCodeInput = train.code } label: {
                                HStack(spacing: 8) {
                                    Text(train.code).bold().foregroundColor(.primary)
                                    Chip(text: train.typeName)
                                    Spacer()
                                    Text("\(train.fromName) → \(train.toName)")
                                        .font(.caption).foregroundColor(.secondary)
                                        .lineLimit(1)
                                }
                                .padding(.vertical, 8)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            if train.code != candidates.last?.code { Divider() }
                        }
                    }
                }
            }
        }
    }

    private func submitCompare() {
        let q = OfflineData.normalizedTrainCode(trainCodeInput)
        if q.isEmpty {
            trainCodeMessage = nil
            onCompare(before, after, nil)
        } else if pack.train(code: q) != nil {
            trainCodeMessage = nil
            onCompare(before, after, q)
        } else if pack.searchTrainCount(q) > 0 {
            trainCodeMessage = "没有正好是 \(q) 的车次，点下面候选选一趟，或清空车次号按站对比。"
        } else {
            trainCodeMessage = "离线包无此车次：\(q)，清空车次号可按站对比。"
        }
    }

    private func dateRow(title: String, date: Binding<Date>) -> some View {
        HStack {
            Text(title).foregroundColor(.secondary)
            Spacer()
            DatePicker("", selection: date, in: pack.packDateRange, displayedComponents: .date)
                .labelsHidden()
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .ttInnerCard(cornerRadius: 12)
    }

    private func stationButton(title: String, station: Station, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.caption).foregroundColor(.secondary)
                Text(station.name).font(.title3).bold().foregroundColor(.primary)
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12).padding(.vertical, 10)
            .ttInnerCard(cornerRadius: 12)
        }
        .buttonStyle(.plain)
    }
}

struct CompareResultsView: View {
    var from: Station
    var to: Station
    var before: Date
    var after: Date
    var trainCode: String? = nil
    var onSelectTrain: ((TrainResult, Station, Station, Date) -> Void)? = nil
    @State private var showUnchanged = false

    private var beforeList: [TrainResult] { OfflineData.shared.query(from: from, to: to, date: before) }
    private var afterList: [TrainResult] { OfflineData.shared.query(from: from, to: to, date: after) }

    private struct Groups {
        var added: [TrainResult] = []
        var removed: [TrainResult] = []
        var changed: [(old: TrainResult, new: TrainResult)] = []
        var renumbered: [(old: TrainResult, new: TrainResult)] = []
        var unchanged: [TrainResult] = []
    }

    private func groups() -> Groups {
        var g = Groups()
        let beforeByCode = Dictionary(uniqueKeysWithValues: beforeList.map { ($0.train.code, $0) })
        let afterByCode = Dictionary(uniqueKeysWithValues: afterList.map { ($0.train.code, $0) })
        var removedPool: [TrainResult] = []
        var addedPool: [TrainResult] = []
        for r in afterList {
            if let old = beforeByCode[r.train.code] {
                if old.departMin != r.departMin || old.arriveMin != r.arriveMin {
                    g.changed.append((old, r))
                } else {
                    g.unchanged.append(r)
                }
            } else {
                addedPool.append(r)
            }
        }
        for r in beforeList where afterByCode[r.train.code] == nil {
            removedPool.append(r)
        }
        // 疑似改号配对：始发终到相同、本站发到时刻相近（各差 <=30 分），
        // 按时刻差最小贪心配对；只是推测，界面注明疑似。
        var usedAdded = Set<String>()
        for old in removedPool {
            let match = addedPool
                .filter { !usedAdded.contains($0.train.code)
                    && $0.train.fromName == old.train.fromName
                    && $0.train.toName == old.train.toName
                    && abs($0.departMin - old.departMin) <= 30
                    && abs($0.arriveMin - old.arriveMin) <= 30 }
                .min { abs($0.departMin - old.departMin) + abs($0.arriveMin - old.arriveMin)
                     < abs($1.departMin - old.departMin) + abs($1.arriveMin - old.arriveMin) }
            if let match {
                usedAdded.insert(match.train.code)
                g.renumbered.append((old, match))
            } else {
                g.removed.append(old)
            }
        }
        g.added = addedPool.filter { !usedAdded.contains($0.train.code) }
        return g
    }

    var body: some View {
        if let code = trainCode {
            singleTrainBody(code: code)
        } else {
            stationBody
        }
    }

    // 单车次调图对比：只看这一趟在两日期开行与否与图定时刻
    @ViewBuilder
    private func singleTrainBody(code: String) -> some View {
        ScrollView {
            VStack(spacing: 12) {
                if let train = OfflineData.shared.train(code: code),
                   let result = OfflineData.shared.fullResult(for: train) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            Text(train.code).font(.title3).bold()
                            Chip(text: train.typeName)
                            Spacer()
                            Text("\(train.fromName) → \(train.toName)")
                                .font(.caption).foregroundColor(.secondary)
                        }
                        Text("图定时刻 \(train.fromName) \(fmtMin(result.departMin)) 发 → \(train.toName) \(fmtMin(result.arriveMin))\(dayLabel(result.arriveMin)) 到 · 历时 \(fmtDuration(result.durationMin))。同一数据包内时刻不变，对比看两日期开行与否。")
                            .font(.caption).foregroundColor(.secondary)
                        Divider()
                        singleDayRow(title: "调图前", date: before, train: train)
                        singleDayRow(title: "调图后", date: after, train: train)
                        let runsBefore = OfflineData.shared.runs(train, on: before)
                        let runsAfter = OfflineData.shared.runs(train, on: after)
                        Text(runsBefore == runsAfter
                             ? (runsBefore ? "结论：两日期都开行，时刻未变。" : "结论：两日期都不开行。")
                             : (runsAfter ? "结论：调图后新增开行（调图前不开行）。" : "结论：调图后取消开行（调图前开行）。"))
                            .font(.subheadline).bold()
                            .foregroundColor(runsBefore == runsAfter ? .primary : (runsAfter ? .green : .red))
                        if !runsAfter && OfflineData.shared.dayOffset(for: after) != nil {
                            renumberSection(train: train)
                        }
                        if let onSelectTrain,
                           let f = OfflineData.shared.station(named: train.fromName),
                           let t = OfflineData.shared.station(named: train.toName) {
                            Button("查看全部停站时刻") {
                                onSelectTrain(result, f, t, after)
                            }
                            .ttGlassButton()
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .ttSolidCard()
                } else {
                    VStack(spacing: 8) {
                        Text("离线包无此车次：\(code)").bold()
                        Text("数据包覆盖 \(OfflineData.shared.feedStartText) 至 \(OfflineData.shared.feedEndText)，查不到不等于现实中没有这趟车。")
                            .font(.caption).foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(16)
                    .ttSolidCard()
                }
            }
            .padding()
            .ttReadableWidth(980)
        }
        .ttPageBackground()
        .navigationTitle("对比结果")
        .navigationBarTitleDisplayMode(.inline)
    }

    // 调图后不开行时：找疑似改号候选（始发终到相同/时刻相近/停站相近），无候选如实说
    @ViewBuilder
    private func renumberSection(train: OfflineTrain) -> some View {
        let candidates = OfflineData.shared.renumberCandidates(for: train, before: before, after: after)
        Divider()
        if candidates.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text("未找到疑似改号").font(.subheadline).bold().foregroundColor(.purple)
                Text("调图后日期没有始发终到相同、发到时刻相近的新增车次，\(train.code) 疑似直接取消开行（离线包推测）。")
                    .font(.caption).foregroundColor(.secondary)
            }
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Text("调图后改成什么车次号？").font(.subheadline).bold().foregroundColor(.purple)
                ForEach(candidates) { cand in
                    Button {
                        if let result = OfflineData.shared.fullResult(for: cand.train),
                           let f = OfflineData.shared.station(named: cand.train.fromName),
                           let t = OfflineData.shared.station(named: cand.train.toName) {
                            onSelectTrain?(result, f, t, after)
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 8) {
                                Text("疑似改号为 \(cand.train.code)").bold().foregroundColor(.primary)
                                Chip(text: cand.train.typeName)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption).foregroundColor(.secondary)
                            }
                            Text("依据：\(cand.basisText)（仅为推测，点看详情）")
                                .font(.caption).foregroundColor(.secondary)
                                .multilineTextAlignment(.leading)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func singleDayRow(title: String, date: Date, train: OfflineTrain) -> some View {
        let inPack = OfflineData.shared.dayOffset(for: date) != nil
        let runs = OfflineData.shared.runs(train, on: date)
        return HStack(spacing: 8) {
            Text(title).foregroundColor(.secondary)
            Text(OfflineCache.dayText(date))
            Spacer()
            Text(!inPack ? "超出数据包覆盖期" : (runs ? "开行" : "不开行"))
                .bold()
                .foregroundColor(!inPack ? .orange : (runs ? .green : .red))
        }
        .font(.subheadline)
    }

    private var stationBody: some View {
        let g = groups()
        return ScrollView {
            VStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(from.name) → \(to.name)").font(.headline)
                    Text("调图前 \(OfflineCache.dayText(before)) 共 \(beforeList.count) 趟 · 调图后 \(OfflineCache.dayText(after)) 共 \(afterList.count) 趟")
                        .font(.caption).foregroundColor(.secondary)
                    Text("新增 \(g.added.count) · 取消 \(g.removed.count) · 时刻变更 \(g.changed.count) · 疑似改号 \(g.renumbered.count) · 未变化 \(g.unchanged.count)")
                        .font(.caption).bold()
                    Text("离线数据包内时刻不变，差异主要来自开行日不同。")
                        .font(.caption2).foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .ttSolidCard()

                if !g.added.isEmpty {
                    sectionCard(title: "新增车次（调图后开行）", color: .green) {
                        ForEach(g.added) { trainLine($0) }
                    }
                }
                if !g.removed.isEmpty {
                    sectionCard(title: "取消车次（调图后不开行）", color: .red) {
                        ForEach(g.removed) { trainLine($0) }
                    }
                }
                if !g.changed.isEmpty {
                    sectionCard(title: "时刻变更", color: .orange) {
                        ForEach(Array(g.changed.enumerated()), id: \.offset) { _, pair in
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 8) {
                                    Text(pair.new.train.code).bold()
                                    Chip(text: pair.new.train.typeName)
                                }
                                Text("\(fmtMin(pair.old.departMin))→\(fmtMin(pair.old.arriveMin)) 改为 \(fmtMin(pair.new.departMin))→\(fmtMin(pair.new.arriveMin))")
                                    .font(.caption).foregroundColor(.secondary)
                            }
                        }
                    }
                }
                if !g.renumbered.isEmpty {
                    sectionCard(title: "疑似改号", color: .purple) {
                        ForEach(Array(g.renumbered.enumerated()), id: \.offset) { _, pair in
                            Button {
                                onSelectTrain?(pair.new, from, to, after)
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 8) {
                                        Text("疑似改号为 \(pair.new.train.code)（原 \(pair.old.train.code)）").bold()
                                            .foregroundColor(.primary)
                                        Chip(text: pair.new.train.typeName)
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.caption).foregroundColor(.secondary)
                                    }
                                    Text("依据：始发终到相同（\(pair.new.train.fromName) → \(pair.new.train.toName)）· 本站 \(fmtMin(pair.old.departMin))→\(fmtMin(pair.old.arriveMin)) 改为 \(fmtMin(pair.new.departMin))→\(fmtMin(pair.new.arriveMin))（仅为推测，点看详情）")
                                        .font(.caption).foregroundColor(.secondary)
                                        .multilineTextAlignment(.leading)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                if beforeList.isEmpty && afterList.isEmpty {
                    sameCityCompareSection
                }
                sectionCard(title: "未变化 \(g.unchanged.count) 趟", color: .secondary) {
                    Button(showUnchanged ? "收起" : "展开查看") { showUnchanged.toggle() }
                        .ttGlassButton()
                    if showUnchanged {
                        ForEach(g.unchanged) { trainLine($0) }
                    }
                }
            }
            .padding()
            .ttReadableWidth(980)
        }
        .ttPageBackground()
        .navigationTitle("对比结果")
        .navigationBarTitleDisplayMode(.inline)
    }

    // 站到站两日期都无车时：同城其他站替代（实际发到站逐趟标明，可点进详情）
    @ViewBuilder
    private var sameCityCompareSection: some View {
        let afterAlts = OfflineData.shared.sameCityAlternatives(from: from, to: to, date: after)
        let useAfter = !afterAlts.isEmpty
        let alts = useAfter ? afterAlts
            : OfflineData.shared.sameCityAlternatives(from: from, to: to, date: before)
        let altDate = useAfter ? after : before
        if !alts.isEmpty {
            sectionCard(title: "同城其他站有车（\(OfflineCache.dayText(altDate))）", color: .blue) {
                Text("\(from.name) → \(to.name) 两日期都无直达。按站名城市前缀推断同城站组合，每趟实际出发/到达站见卡片，请确认车站再出行。")
                    .font(.caption2).foregroundColor(.secondary)
                ForEach(alts) { alt in
                    Button {
                        onSelectTrain?(alt.result, alt.from, alt.to, altDate)
                    } label: {
                        TrainRowView(result: alt.result, fromName: alt.from.name, toName: alt.to.name)
                    }
                    .buttonStyle(.plain)
                }
            }
        } else {
            Text("同城其他站组合在两日期也没有直达车次（离线时刻表）。")
                .font(.caption).foregroundColor(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func sectionCard<Content: View>(title: String, color: Color,
                                            @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.subheadline).bold().foregroundColor(color)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .ttSolidCard()
    }

    private func trainLine(_ r: TrainResult) -> some View {
        HStack(spacing: 8) {
            Text(r.train.code).bold()
            Chip(text: r.train.typeName)
            Spacer()
            Text("\(fmtMin(r.departMin)) → \(fmtMin(r.arriveMin))\(dayLabel(r.arriveMin)) · \(fmtDuration(r.durationMin))")
                .font(.caption).foregroundColor(.secondary)
        }
    }
}
