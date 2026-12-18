import SwiftUI
import MapKit
import CoreLocation

// MARK: - 地图（Apple MapKit，中国区底图数据为高德提供；不接高德 SDK）
// 车站坐标 WGS-84 -> GCJ-02 转换后打点（StationCoords）。
// 全国线网：离线包全部车次相邻停站段去重（运行时生成，不额外塞数据），
// 站间连线示意、非真实轨道几何。车次高亮：该车次全部停站连线粗线异色。

extension Notification.Name {
    static let ttMapSetStation = Notification.Name("ttMapSetStation")
    static let ttMapShowTrain = Notification.Name("ttMapShowTrain")
}

enum RailNetwork {
    /// 按离线包 stations 下标对齐的 GCJ-02 坐标（无坐标为 nil）
    static let coordsByIdx: [CLLocationCoordinate2D?] = {
        OfflineData.shared.stations.map { StationCoords.coordinate(code: $0.code) }
    }()
    /// 去重后的站间线段（stationIdx 对）
    static let segments: [(Int, Int)] = {
        var set = Set<Int>()
        var out: [(Int, Int)] = []
        for train in OfflineData.shared.trains {
            // 同名站两个电报码归一到规范下标，避免同一线段画两遍
            let idx = train.stops.map { OfflineData.shared.canonicalStationIdx($0.stationIdx) }
            for (a, b) in zip(idx, idx.dropFirst()) where a != b {
                let lo = min(a, b), hi = max(a, b)
                let key = lo * 100000 + hi
                if set.insert(key).inserted { out.append((lo, hi)) }
            }
        }
        return out
    }()
}

private final class RailNetworkOverlay: NSObject, MKOverlay {
    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: 35, longitude: 105)
    }
    var boundingMapRect: MKMapRect { MKMapRect.world }
}

private final class RailNetworkRenderer: MKOverlayRenderer {
    override func draw(_ mapRect: MKMapRect, zoomScale: MKZoomScale, in context: CGContext) {
        // 全国视图线太密时淡一点，放大后略粗
        let width = max(0.6 / zoomScale, min(2.2 / zoomScale, 1.4 / zoomScale))
        context.setStrokeColor(UIColor.systemBlue.withAlphaComponent(0.35).cgColor)
        context.setLineWidth(width)
        context.setLineCap(.round)
        let coords = RailNetwork.coordsByIdx
        for (a, b) in RailNetwork.segments {
            guard a < coords.count, b < coords.count,
                  let ca = coords[a], let cb = coords[b] else { continue }
            let pa = MKMapPoint(ca), pb = MKMapPoint(cb)
            let rect = MKMapRect(x: min(pa.x, pb.x), y: min(pa.y, pb.y),
                                 width: abs(pa.x - pb.x), height: abs(pa.y - pb.y))
            guard rect.intersects(mapRect) else { continue }
            context.move(to: point(for: pa))
            context.addLine(to: point(for: pb))
        }
        context.strokePath()
    }
}

private final class StopAnnotation: NSObject, MKAnnotation {
    let coordinate: CLLocationCoordinate2D
    let title: String?
    let isSelectedPin: Bool
    init(coordinate: CLLocationCoordinate2D, title: String, isSelectedPin: Bool) {
        self.coordinate = coordinate
        self.title = title
        self.isSelectedPin = isSelectedPin
    }
}

struct StationMapView: View {
    @State private var region = MKCoordinateRegion(
        center: StationCoords.coordinate(code: "JFT")
            ?? CLLocationCoordinate2D(latitude: 41.179248, longitude: 121.121419),
        span: MKCoordinateSpan(latitudeDelta: 1.2, longitudeDelta: 1.2))
    @State private var focusToken = 0
    @State private var selected: Station? = Station(name: "锦州北", code: "JFT", pinyin: "", abbr: "")
    @State private var keyword = ""
    @State private var showResults = false
    @State private var highlightCode: String?
    @State private var highlightSkipped = 0
    @StateObject private var location = MapLocationHelper()

    private var pack: OfflineData { OfflineData.shared }
    private var results: [Station] {
        keyword.trimmingCharacters(in: .whitespaces).isEmpty
            ? [] : pack.searchStations(keyword)
    }
    private var highlightTrain: OfflineTrain? {
        highlightCode.flatMap { pack.train(code: $0) }
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .top) {
                RailMapView(region: $region, focusToken: focusToken,
                            selected: selected, highlightTrain: highlightTrain,
                            showsUserLocation: location.authorized)
                    .ignoresSafeArea(edges: .bottom)

                VStack(spacing: 8) {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").foregroundColor(.secondary)
                        TextField("搜索站名", text: $keyword)
                            .autocorrectionDisabled()
                            .onChange(of: keyword) { _ in showResults = true }
                        if !keyword.isEmpty {
                            Button {
                                keyword = ""
                                showResults = false
                            } label: {
                                Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
                            }
                        }
                    }
                    .padding(.horizontal, 12).padding(.vertical, 10)
                    .ttSolidCard(cornerRadius: 12)

                    if showResults && !results.isEmpty {
                        ScrollView {
                            VStack(spacing: 0) {
                                ForEach(results.prefix(30)) { station in
                                    Button {
                                        focus(station)
                                    } label: {
                                        HStack {
                                            Text(station.name).foregroundColor(.primary)
                                            Spacer()
                                            if StationCoords.coordinate(code: station.code) == nil {
                                                Text("无坐标").font(.caption).foregroundColor(.secondary)
                                            }
                                        }
                                        .padding(.horizontal, 12).padding(.vertical, 10)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    Divider().padding(.leading, 12)
                                }
                            }
                        }
                        .frame(maxHeight: 320)
                        .ttSolidCard(cornerRadius: 12)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)

                VStack {
                    Spacer()
                    HStack(alignment: .bottom) {
                        Text("线路为站间连线示意")
                            .font(.caption2).foregroundColor(.secondary)
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .ttSolidCard(cornerRadius: 8)
                        Spacer()
                        Button {
                            location.request()
                        } label: {
                            Image(systemName: "location.fill").padding(10)
                        }
                        .ttSolidCard(cornerRadius: 12)
                    }
                    .padding(.horizontal, 16)
                    if let train = highlightTrain {
                        highlightCard(train)
                            .padding(.horizontal, 16)
                            .padding(.bottom, 12)
                    } else if let selected {
                        stationCard(selected)
                            .padding(.horizontal, 16)
                            .padding(.bottom, 12)
                    }
                }
            }
            .navigationTitle("地图")
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: location.updateToken) { _ in
                if let coord = location.coordinate {
                    region = MKCoordinateRegion(
                        center: coord,
                        span: MKCoordinateSpan(latitudeDelta: 0.2, longitudeDelta: 0.2))
                    focusToken += 1
                }
            }
            .onAppear { consumePendingTrain() }
            .onReceive(NotificationCenter.default.publisher(for: .ttMapShowTrain)) { _ in
                consumePendingTrain()
            }
        }
    }

    private func stationCard(_ station: Station) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(station.name).font(.headline)
                Text(station.code).font(.caption).foregroundColor(.secondary)
                Spacer()
                if StationCoords.coordinate(code: station.code) == nil {
                    Text("离线包无此站坐标").font(.caption).foregroundColor(.orange)
                }
            }
            HStack(spacing: 10) {
                Button {
                    setStation(station, isFrom: true)
                } label: {
                    Text("设为出发站").frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .ttProminentButton()
                Button {
                    setStation(station, isFrom: false)
                } label: {
                    Text("设为到达站").frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .ttGlassButton()
            }
        }
        .padding()
        .ttSolidCard()
    }

    private func highlightCard(_ train: OfflineTrain) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(train.code).font(.headline)
                Text("\(train.fromName) → \(train.toName)")
                    .font(.subheadline).foregroundColor(.secondary)
                Spacer()
                Button("清除高亮") { highlightCode = nil }
                    .font(.subheadline)
            }
            Text("共 \(train.stops.count) 个停站，橙线为该车次停站连线示意。"
                 + (highlightSkipped > 0 ? "\(highlightSkipped) 个停站无坐标已跳过。" : ""))
                .font(.caption).foregroundColor(.secondary)
        }
        .padding()
        .ttSolidCard()
    }

    private func focus(_ station: Station) {
        selected = station
        keyword = station.name
        showResults = false
        if let coord = StationCoords.coordinate(code: station.code) {
            region = MKCoordinateRegion(
                center: coord,
                span: MKCoordinateSpan(latitudeDelta: 0.08, longitudeDelta: 0.08))
            focusToken += 1
        }
    }

    private func setStation(_ station: Station, isFrom: Bool) {
        let defaults = UserDefaults.standard
        defaults.set(station.name, forKey: isFrom ? "mapPendingFromName" : "mapPendingToName")
        defaults.set(station.code, forKey: isFrom ? "mapPendingFromCode" : "mapPendingToCode")
        NotificationCenter.default.post(name: .ttMapSetStation, object: nil)
    }

    private func consumePendingTrain() {
        let defaults = UserDefaults.standard
        guard let code = defaults.string(forKey: "mapPendingTrainCode") else { return }
        defaults.removeObject(forKey: "mapPendingTrainCode")
        guard let train = pack.train(code: code) else { return }
        highlightCode = train.code
        let coords = train.stops.compactMap { stop -> CLLocationCoordinate2D? in
            stop.stationIdx < RailNetwork.coordsByIdx.count
                ? RailNetwork.coordsByIdx[stop.stationIdx] : nil
        }
        highlightSkipped = train.stops.count - coords.count
        if let first = coords.first {
            var minLat = first.latitude, maxLat = first.latitude
            var minLon = first.longitude, maxLon = first.longitude
            for c in coords {
                minLat = min(minLat, c.latitude); maxLat = max(maxLat, c.latitude)
                minLon = min(minLon, c.longitude); maxLon = max(maxLon, c.longitude)
            }
            region = MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: (minLat + maxLat) / 2,
                                               longitude: (minLon + maxLon) / 2),
                span: MKCoordinateSpan(latitudeDelta: max(0.3, (maxLat - minLat) * 1.3),
                                       longitudeDelta: max(0.3, (maxLon - minLon) * 1.3)))
            focusToken += 1
        }
    }
}

// MARK: - MKMapView 包装（线网垫底 + 车次高亮 + 标注）

private struct RailMapView: UIViewRepresentable {
    @Binding var region: MKCoordinateRegion
    let focusToken: Int
    let selected: Station?
    let highlightTrain: OfflineTrain?
    let showsUserLocation: Bool

    final class Coordinator: NSObject, MKMapViewDelegate {
        var parent: RailMapView
        var lastFocusToken = -1
        var lastHighlightCode: String?
        var lastSelectedCode: String?
        var highlightOverlay: MKPolyline?
        init(parent: RailMapView) { self.parent = parent }

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if overlay is RailNetworkOverlay {
                return RailNetworkRenderer(overlay: overlay)
            }
            if let line = overlay as? MKPolyline {
                let renderer = MKPolylineRenderer(polyline: line)
                renderer.strokeColor = .systemOrange
                renderer.lineWidth = 4
                renderer.lineCap = .round
                renderer.lineJoin = .round
                return renderer
            }
            return MKOverlayRenderer(overlay: overlay)
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            if annotation is MKUserLocation { return nil }
            guard let stop = annotation as? StopAnnotation else { return nil }
            if stop.isSelectedPin {
                let view = MKMarkerAnnotationView(annotation: annotation, reuseIdentifier: "pin")
                view.markerTintColor = .systemRed
                view.canShowCallout = true
                return view
            }
            let view = MKAnnotationView(annotation: annotation, reuseIdentifier: "stop")
            let dot = UIView(frame: CGRect(x: 0, y: 0, width: 10, height: 10))
            dot.backgroundColor = .systemOrange
            dot.layer.cornerRadius = 5
            dot.layer.borderWidth = 1.5
            dot.layer.borderColor = UIColor.white.cgColor
            view.addSubview(dot)
            view.frame = dot.frame
            view.canShowCallout = true
            return view
        }

        func mapView(_ mapView: MKMapView, regionDidChangeAnimated animated: Bool) {
            parent.region = mapView.region
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator
        map.showsUserLocation = showsUserLocation
        map.addOverlay(RailNetworkOverlay(), level: .aboveRoads)
        map.setRegion(region, animated: false)
        context.coordinator.lastFocusToken = focusToken
        syncAnnotations(map, context: context)
        syncHighlight(map, context: context)
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        context.coordinator.parent = self
        map.showsUserLocation = showsUserLocation
        if context.coordinator.lastFocusToken != focusToken {
            context.coordinator.lastFocusToken = focusToken
            map.setRegion(region, animated: true)
        }
        if context.coordinator.lastSelectedCode != selected?.code
            || context.coordinator.lastHighlightCode != highlightTrain?.code {
            syncAnnotations(map, context: context)
        }
        if context.coordinator.lastHighlightCode != highlightTrain?.code {
            syncHighlight(map, context: context)
        }
    }

    private func syncAnnotations(_ map: MKMapView, context: Context) {
        context.coordinator.lastSelectedCode = selected?.code
        let old = map.annotations.filter { $0 is StopAnnotation }
        map.removeAnnotations(old)
        var anns: [StopAnnotation] = []
        if let train = highlightTrain {
            for stop in train.stops {
                guard stop.stationIdx < RailNetwork.coordsByIdx.count,
                      let coord = RailNetwork.coordsByIdx[stop.stationIdx] else { continue }
                anns.append(StopAnnotation(
                    coordinate: coord,
                    title: OfflineData.shared.stationName(stop.stationIdx),
                    isSelectedPin: false))
            }
        } else if let selected, let coord = StationCoords.coordinate(code: selected.code) {
            anns.append(StopAnnotation(coordinate: coord, title: selected.name,
                                       isSelectedPin: true))
        }
        map.addAnnotations(anns)
    }

    private func syncHighlight(_ map: MKMapView, context: Context) {
        context.coordinator.lastHighlightCode = highlightTrain?.code
        if let old = context.coordinator.highlightOverlay {
            map.removeOverlay(old)
            context.coordinator.highlightOverlay = nil
        }
        guard let train = highlightTrain else { return }
        var coords = train.stops.compactMap { stop -> CLLocationCoordinate2D? in
            stop.stationIdx < RailNetwork.coordsByIdx.count
                ? RailNetwork.coordsByIdx[stop.stationIdx] : nil
        }
        guard coords.count >= 2 else { return }
        let line = MKPolyline(coordinates: &coords, count: coords.count)
        context.coordinator.highlightOverlay = line
        map.addOverlay(line, level: .aboveLabels)
    }
}

private final class MapLocationHelper: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var authorized = false
    @Published var coordinate: CLLocationCoordinate2D?
    @Published var updateToken = 0
    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        authorized = manager.authorizationStatus == .authorizedWhenInUse
            || manager.authorizationStatus == .authorizedAlways
    }

    func request() {
        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        } else if authorized {
            manager.requestLocation()
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorized = manager.authorizationStatus == .authorizedWhenInUse
            || manager.authorizationStatus == .authorizedAlways
        if authorized { manager.requestLocation() }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        // 系统定位在中国区返回 GCJ-02，可直接用于 MapKit 底图
        coordinate = locations.last?.coordinate
        updateToken += 1
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
}
