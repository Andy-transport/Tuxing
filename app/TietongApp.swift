import SwiftUI

@main
struct TietongApp: App {
    @State private var selectedTab = 0
    @State private var showSplash = true
    @State private var splashOpacity = 1.0
    @State private var dataReady = false
    var body: some Scene {
        WindowGroup {
            ZStack {
            if dataReady {
            // 底部 Tab 栏保持系统原生，iOS 26 自动为液态玻璃底栏
            // 数据就绪后才构建 TabView，且先在不透明开屏下构建完成再淡出开屏，
            // 不做双层交叉淡入，避免开屏闪/跳
            TabView(selection: $selectedTab) {
                TrainQueryView()
                    .tabItem { Label("车次", systemImage: "tram.fill") }
                    .tag(0)
                RoutingQueryView()
                    .tabItem { Label("交路", systemImage: "arrow.triangle.branch") }
                    .tag(1)
                PlanMapView()
                    .tabItem { Label("规划图", systemImage: "map") }
                    .tag(2)
                StationMapView()
                    .tabItem { Label("地图", systemImage: "mappin.and.ellipse") }
                    .tag(3)
                AboutView()
                    .tabItem { Label("关于", systemImage: "info.circle") }
                    .tag(4)
            }
            .ttSidebarAdaptable()
            .onReceive(NotificationCenter.default.publisher(for: .ttMapSetStation)) { _ in
                selectedTab = 0
            }
            .onReceive(NotificationCenter.default.publisher(for: .ttMapShowTrain)) { _ in
                selectedTab = 3
            }
            }
            if showSplash {
                // 开屏：浅色白底 / 深色黑底（systemBackground），图标居中，下方英文名 TrackGo
                // 与系统 LaunchScreen 像素级一致，消除切换闪跳：
                // - 忽略安全区按全屏绝对定位（旧版 VStack 在安全区内居中再 offset，
                //   与 LaunchScreen 全屏居中差约 12.5pt，切换时图标/文字上跳）
                // - 图标中心 = 全屏中心 y-36，96x96；文字框高 34，中心 = 全屏中心 y+45
                //   （= 图标底 +16 间距 + 半框高），与 storyboard 约束逐项相同
                // - 图标用烘焙圆角透明角的 SplashIcon.png，LaunchScreen 与此处共用同一文件
                //   （旧版 LaunchScreen 方角、此处圆角裁切，形状闪变）
                GeometryReader { geo in
                    ZStack {
                        Color(.systemBackground)
                        if let icon = UIImage(named: "SplashIcon") {
                            Image(uiImage: icon)
                                .resizable()
                                .frame(width: 96, height: 96)
                                .position(x: geo.size.width / 2, y: geo.size.height / 2 - 36)
                        }
                        Text("TrackGo")
                            .font(.system(size: 28, weight: .semibold))
                            .foregroundColor(.primary)
                            .frame(width: 200, height: 34)
                            .position(x: geo.size.width / 2, y: geo.size.height / 2 + 45)
                    }
                }
                .ignoresSafeArea()
                .opacity(splashOpacity)
                .zIndex(1)
            }
            }
            .task {
                // 重活全放后台：离线包 gunzip/JSON 解析/建索引、坐标表、全国线网段生成，
                // 不阻塞主线程。开屏最短停留约 0.6 秒，数据慢时等数据就绪再进主页。
                let start = ContinuousClock.now
                await Task.detached(priority: .userInitiated) {
                    _ = OfflineData.shared
                    _ = RailNetwork.coordsByIdx
                    _ = RailNetwork.segments
                }.value
                let elapsed = ContinuousClock.now - start
                let minSplash: Duration = .milliseconds(600)
                if elapsed < minSplash {
                    try? await Task.sleep(for: minSplash - elapsed)
                }
                // 先让 TabView 在不透明开屏下构建并完成首帧布局（无动画、不交叉淡入），
                // 再只淡出开屏一层，淡完移除（此时已全透明，移除无闪烁）
                dataReady = true
                try? await Task.sleep(for: .milliseconds(80))
                withAnimation(.easeOut(duration: 0.25)) {
                    splashOpacity = 0
                }
                try? await Task.sleep(for: .milliseconds(300))
                showSplash = false
            }
        }
    }
}


extension View {
    // Duo 展开 / iPad 宽屏底栏转系统原生侧栏（iOS 18+），折叠外屏与 iPhone 保持底栏
    @ViewBuilder
    func ttSidebarAdaptable() -> some View {
        if #available(iOS 18.0, *) {
            self.tabViewStyle(.sidebarAdaptable)
        } else {
            self
        }
    }
}
