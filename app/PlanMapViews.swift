import SwiftUI
import PhotosUI
import ImageIO
import UIKit

// MARK: - 规划图（多图列表；用户从相册选图，只存本机沙盒，不上传、不进安装包）

private struct PlanMapItem: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var pixelW: Int
    var pixelH: Int
    var bytes: Int
    var createdAt: Date
}

private enum PlanMapStore {
    static var dirURL: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent("planmap")
    }
    static var indexURL: URL { dirURL.appendingPathComponent("index.json") }
    /// 旧版单图文件（1.0.0 (6)-(9)），首次打开新版时迁移进列表，不丢图。
    static var legacyURL: URL { dirURL.appendingPathComponent("planmap-image") }
    static func fileURL(id: String) -> URL { dirURL.appendingPathComponent("\(id).img") }
    static func thumbURL(id: String) -> URL { dirURL.appendingPathComponent("\(id)-thumb.jpg") }

    static func ensureDir() throws {
        try FileManager.default.createDirectory(at: dirURL, withIntermediateDirectories: true)
    }

    static func loadIndex() -> [PlanMapItem] {
        guard let data = try? Data(contentsOf: indexURL),
              let items = try? JSONDecoder().decode([PlanMapItem].self, from: data) else {
            return []
        }
        // 文件已被删的条目不显示
        return items.filter { FileManager.default.fileExists(atPath: fileURL(id: $0.id).path) }
    }

    static func saveIndex(_ items: [PlanMapItem]) {
        guard let data = try? JSONEncoder().encode(items) else { return }
        try? ensureDir()
        try? data.write(to: indexURL, options: .atomic)
    }

    /// 迁移旧单图：移动为列表第一张，成功后删旧文件；失败则保留旧文件下次再试。
    static func migrateLegacy(into items: inout [PlanMapItem]) {
        guard FileManager.default.fileExists(atPath: legacyURL.path),
              let data = try? Data(contentsOf: legacyURL),
              let meta = metadata(from: data) else { return }
        let id = UUID().uuidString
        do {
            try ensureDir()
            try data.write(to: fileURL(id: id), options: .atomic)
            if let thumb = thumbnailData(from: data) {
                try? thumb.write(to: thumbURL(id: id), options: .atomic)
            }
            items.insert(PlanMapItem(id: id, name: "规划图",
                                     pixelW: meta.0, pixelH: meta.1,
                                     bytes: data.count, createdAt: Date()), at: 0)
            saveIndex(items)
            try? FileManager.default.removeItem(at: legacyURL)
        } catch {
            try? FileManager.default.removeItem(at: fileURL(id: id))
        }
    }

    static func add(data: Data, name: String) throws -> PlanMapItem {
        guard let meta = metadata(from: data) else {
            throw NSError(domain: "PlanMap", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "这张图片打不开"])
        }
        try ensureDir()
        let id = UUID().uuidString
        try data.write(to: fileURL(id: id), options: .atomic)
        if let thumb = thumbnailData(from: data) {
            try? thumb.write(to: thumbURL(id: id), options: .atomic)
        }
        return PlanMapItem(id: id, name: name, pixelW: meta.0, pixelH: meta.1,
                           bytes: data.count, createdAt: Date())
    }

    static func delete(_ item: PlanMapItem) {
        try? FileManager.default.removeItem(at: fileURL(id: item.id))
        try? FileManager.default.removeItem(at: thumbURL(id: item.id))
    }

    static func metadata(from data: Data) -> (Int, Int)? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              CGImageSourceGetCount(source) > 0 else { return nil }
        var w = 0, h = 0
        if let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] {
            w = (props[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue ?? 0
            h = (props[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue ?? 0
        }
        // 能生成缩略图才算打得开
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 64
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        if w == 0 { w = cg.width }
        if h == 0 { h = cg.height }
        return (w, h)
    }

    static func thumbnailData(from data: Data) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 512,
            kCGImageSourceShouldCacheImmediately: true
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        return UIImage(cgImage: cg).jpegData(compressionQuality: 0.8)
    }

    /// 原图只存文件；显示用降采样图（最长边 8192）。
    /// 取舍：用户原图约 24014×19347（464MP），全分辨率解码约 1.9GB 必闪退；
    /// 8192 长边解码约 8192×6599×4≈216MB，现代 iPhone 可承受，
    /// 放大看站名约为原图 1/2.9 清晰度；12288 长边约 486MB 风险太高不取。
    static func displayImage(id: String) -> UIImage? {
        guard let source = CGImageSourceCreateWithURL(fileURL(id: id) as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 8192,
            kCGImageSourceShouldCacheImmediately: true
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        return UIImage(cgImage: cg)
    }
}

private func planMapByteText(_ bytes: Int) -> String {
    if bytes >= 1_000_000 {
        return String(format: "%.1f MB", Double(bytes) / 1_000_000)
    }
    return "\(max(1, bytes / 1000)) KB"
}

struct PlanMapView: View {
    @State private var items: [PlanMapItem] = []
    @State private var loaded = false
    @State private var showPicker = false
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var busy = false
    @State private var errorText: String?
    @State private var pendingDelete: PlanMapItem?
    @State private var renaming: PlanMapItem?
    @State private var renameText = ""

    var body: some View {
        NavigationStack {
            ZStack {
                Color(UIColor.systemGroupedBackground).ignoresSafeArea()
                if items.isEmpty {
                    emptyState
                } else {
                    listView
                }
                if busy {
                    ProgressView("正在载入图片…")
                        .padding(20)
                        .ttSolidCard()
                }
            }
            .navigationTitle("规划图")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showPicker = true
                    } label: {
                        Label("添加图片", systemImage: "plus")
                    }
                }
            }
            .navigationDestination(for: String.self) { id in
                if let item = items.first(where: { $0.id == id }) {
                    PlanMapDetailView(item: item)
                } else {
                    Text("这张图已删除").foregroundColor(.secondary)
                }
            }
            .photosPicker(isPresented: $showPicker, selection: $pickerItems,
                          maxSelectionCount: 20, matching: .images)
            .onChange(of: pickerItems) { picked in
                guard !picked.isEmpty else { return }
                Task { await importPicked(picked) }
            }
            .confirmationDialog("删除这张规划图？",
                                isPresented: Binding(get: { pendingDelete != nil },
                                                     set: { if !$0 { pendingDelete = nil } }),
                                titleVisibility: .visible) {
                Button("删除图片", role: .destructive) {
                    if let item = pendingDelete { delete(item) }
                    pendingDelete = nil
                }
                Button("取消", role: .cancel) { pendingDelete = nil }
            } message: {
                Text("只删 App 本机存的这张图，相册原图不受影响。")
            }
            .alert("重命名", isPresented: Binding(get: { renaming != nil },
                                                 set: { if !$0 { renaming = nil } })) {
                TextField("名称", text: $renameText)
                Button("保存") { saveRename() }
                Button("取消", role: .cancel) { renaming = nil }
            }
            .alert("规划图", isPresented: Binding(
                get: { errorText != nil },
                set: { if !$0 { errorText = nil } }
            )) {
                Button("好", role: .cancel) {}
            } message: {
                Text(errorText ?? "")
            }
            .task { await loadExisting() }
        }
    }

    private var listView: some View {
        List {
            Section {
                ForEach(items) { item in
                    NavigationLink(value: item.id) {
                        PlanMapRow(item: item)
                    }
                    .listRowBackground(Color(UIColor.secondarySystemGroupedBackground))
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) {
                            pendingDelete = item
                        } label: {
                            Label("删除", systemImage: "trash")
                        }
                        Button {
                            renameText = item.name
                            renaming = item
                        } label: {
                            Label("重命名", systemImage: "pencil")
                        }
                        .tint(.orange)
                    }
                    .contextMenu {
                        Button {
                            renameText = item.name
                            renaming = item
                        } label: {
                            Label("重命名", systemImage: "pencil")
                        }
                        Button(role: .destructive) {
                            pendingDelete = item
                        } label: {
                            Label("删除", systemImage: "trash")
                        }
                    }
                }
            } footer: {
                Text("图片只存这台设备，不上传。点开可双指放大、拖动查看。")
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .ttReadableWidth(860)
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "map")
                .font(.system(size: 52))
                .foregroundColor(.secondary)
            Text("从相册选择规划图")
                .font(.headline)
            Text("可添加多张规划图存到 App 本机，点开双指放大、拖动查看。图片只存这台设备，不上传。")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 36)
            Button {
                showPicker = true
            } label: {
                Label("选择图片", systemImage: "photo.on.rectangle.angled")
                    .padding(.horizontal, 14).padding(.vertical, 6)
            }
            .ttProminentButton()
        }
        .padding(28)
        .ttSolidCard()
        .padding(.horizontal, 24)
    }

    private func loadExisting() async {
        guard !loaded else { return }
        loaded = true
        busy = true
        let result = await Task.detached(priority: .userInitiated) { () -> [PlanMapItem] in
            var items = PlanMapStore.loadIndex()
            PlanMapStore.migrateLegacy(into: &items)
            return items
        }.value
        items = result
        busy = false
    }

    private func importPicked(_ picked: [PhotosPickerItem]) async {
        busy = true
        defer {
            busy = false
            pickerItems = []
        }
        var added: [PlanMapItem] = []
        var failed = 0
        for item in picked {
            do {
                guard let data = try await item.loadTransferable(type: Data.self) else {
                    failed += 1
                    continue
                }
                let name = "规划图 \(items.count + added.count + 1)"
                let newItem = try await Task.detached(priority: .userInitiated) {
                    try PlanMapStore.add(data: data, name: name)
                }.value
                added.append(newItem)
            } catch {
                failed += 1
            }
        }
        if !added.isEmpty {
            items.append(contentsOf: added)
            PlanMapStore.saveIndex(items)
        }
        if failed > 0 {
            errorText = added.isEmpty
                ? "选的图片打不开，换一张试试。"
                : "已添加 \(added.count) 张，\(failed) 张打不开已跳过。"
        }
    }

    private func delete(_ item: PlanMapItem) {
        PlanMapStore.delete(item)
        items.removeAll { $0.id == item.id }
        PlanMapStore.saveIndex(items)
    }

    private func saveRename() {
        guard let target = renaming else { return }
        let name = renameText.trimmingCharacters(in: .whitespacesAndNewlines)
        renaming = nil
        guard !name.isEmpty,
              let idx = items.firstIndex(where: { $0.id == target.id }) else { return }
        items[idx].name = name
        PlanMapStore.saveIndex(items)
    }
}

private struct PlanMapRow: View {
    let item: PlanMapItem
    @State private var thumb: UIImage?

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if let thumb {
                    Image(uiImage: thumb)
                        .resizable()
                        .scaledToFill()
                } else {
                    Image(systemName: "photo")
                        .foregroundColor(.secondary)
                }
            }
            .frame(width: 72, height: 54)
            .background(Color(UIColor.tertiarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 3) {
                Text(item.name)
                    .font(.body)
                    .lineLimit(1)
                Text("\(item.pixelW)×\(item.pixelH) · \(planMapByteText(item.bytes))")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            Spacer()
        }
        .padding(.vertical, 4)
        .task(id: item.id) {
            if thumb == nil {
                let id = item.id
                thumb = await Task.detached(priority: .utility) {
                    UIImage(contentsOfFile: PlanMapStore.thumbURL(id: id).path)
                }.value
            }
        }
    }
}

private struct PlanMapDetailView: View {
    let item: PlanMapItem
    @State private var image: UIImage?
    @State private var failed = false

    var body: some View {
        ZStack {
            Color(UIColor.systemGroupedBackground).ignoresSafeArea()
            if let image {
                ZoomableImageView(image: image, imageID: item.id.hashValue)
                    .ignoresSafeArea(edges: .bottom)
                VStack {
                    Spacer()
                    Text("原图 \(item.pixelW)×\(item.pixelH) · \(planMapByteText(item.bytes)) · 只存本机")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .ttSolidCard(cornerRadius: 10)
                        .padding(.bottom, 10)
                }
            } else if failed {
                Text("这张图片打不开").foregroundColor(.secondary)
            } else {
                ProgressView("正在载入图片…")
                    .padding(20)
                    .ttSolidCard()
            }
        }
        .navigationTitle(item.name)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: item.id) {
            let id = item.id
            let loaded = await Task.detached(priority: .userInitiated) {
                PlanMapStore.displayImage(id: id)
            }.value
            if let loaded {
                image = loaded
            } else {
                failed = true
            }
        }
    }
}

// MARK: - 可缩放图片（UIScrollView：双指缩放、拖动平移、双击放大/还原）

private final class ZoomScrollView: UIScrollView, UIScrollViewDelegate {
    let imageView = UIImageView()
    private var lastBoundsSize: CGSize = .zero
    private var fittedOnce = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        delegate = self
        backgroundColor = .systemGroupedBackground
        showsHorizontalScrollIndicator = false
        showsVerticalScrollIndicator = false
        bouncesZoom = true
        imageView.contentMode = .scaleAspectFit
        addSubview(imageView)
        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        addGestureRecognizer(doubleTap)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(image: UIImage) {
        imageView.image = image
        imageView.frame = CGRect(origin: .zero, size: image.size)
        contentSize = image.size
        fittedOnce = false
        lastBoundsSize = .zero
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard imageView.image != nil, bounds.width > 0, bounds.height > 0 else { return }
        if bounds.size != lastBoundsSize {
            let wasFitted = !fittedOnce || zoomScale <= minimumZoomScale * 1.01
            lastBoundsSize = bounds.size
            let fit = min(bounds.width / contentSize.width, bounds.height / contentSize.height)
            minimumZoomScale = fit
            maximumZoomScale = max(1.0, fit * 8)
            if wasFitted {
                zoomScale = fit
                fittedOnce = true
            }
        }
        centerContent()
    }

    private func centerContent() {
        let frame = imageView.frame
        let insetX = max(0, (bounds.width - frame.width) / 2)
        let insetY = max(0, (bounds.height - frame.height) / 2)
        contentInset = UIEdgeInsets(top: insetY, left: insetX, bottom: insetY, right: insetX)
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? { imageView }

    func scrollViewDidZoom(_ scrollView: UIScrollView) { centerContent() }

    @objc private func handleDoubleTap(_ gesture: UITapGestureRecognizer) {
        if zoomScale > minimumZoomScale * 1.01 {
            setZoomScale(minimumZoomScale, animated: true)
        } else {
            let target = min(maximumZoomScale, minimumZoomScale * 3)
            let point = gesture.location(in: imageView)
            let size = CGSize(width: bounds.width / target, height: bounds.height / target)
            let rect = CGRect(x: point.x - size.width / 2,
                              y: point.y - size.height / 2,
                              width: size.width, height: size.height)
            zoom(to: rect, animated: true)
        }
    }
}

private struct ZoomableImageView: UIViewRepresentable {
    let image: UIImage
    let imageID: Int

    final class Coordinator {
        var currentID = -1
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> ZoomScrollView {
        let view = ZoomScrollView()
        view.configure(image: image)
        context.coordinator.currentID = imageID
        return view
    }

    func updateUIView(_ view: ZoomScrollView, context: Context) {
        if context.coordinator.currentID != imageID {
            context.coordinator.currentID = imageID
            view.configure(image: image)
        }
    }
}
