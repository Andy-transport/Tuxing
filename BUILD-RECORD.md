# 铁通 1.0.0 (1) 构建记录
- 源码：~/workspace/tietong/（SwiftUI 原生，iOS 16+，iPhone+iPad）
- 构建：CircleCI macOS Xcode 27.3，裸 swiftc。借 Andy-transport/VitreaCard 的 tietong-build 分支编译（连接器建不了新仓库、子代理无浏览器；main 未动，分支可删）。提交 42d7405（源码）+ ebc1285（用户图标），pipeline #7/#8 success。
- 成品：~/workspace/your_files/Tietong-1.0.0-unsigned.ipa（未签名）
- 图标：用户供图银黑高铁车头，抠掉深灰圆角框、铺满方形 1024 无透明，深浅色同图。
- 未实测：VM 海外出口连 kyfw.12306.cn / rail.re 超时，两数据源均未在本机实测；须国内真机验证。

## 第二版 1.0.0 (2) — 2026-12-18
- 名称：中文「途行」，英文 TrackGo（en 显示名 TrackGo / zh-Hans 途行），Bundle ID 不变 com.andytransport.tietong，覆盖安装保数据。IPA：Tuxing-1.0.0-unsigned.ipa（1.8MB，SHA256 6b206cb751bfbf2d060b7bde6cf8654f6da8f2e730eb0bbcfaf2339ec8538a5d）。
- 彻底不连 12306（官方条款不允许未经认可的机器人/爬虫访问）：删全部 12306 请求与域名，包内二进制 grep 12306.cn/kyfw 均为 0，仅关于页纯文字「以12306为准」声明。删余票/票价/只看有票。
- 车次/调图对比/站表完全离线：预置 trains.json.gz（750,118 B，SHA256 与离线包 README 一致，12,127 趟/3,293 站，2026-12-01 至 2027-03-06，feed 20261216），启动本地 gunzip（Compression 框架）解析建索引。类型口径 G/D/C/S市域/Z/N特快/V快速/Y旅游，筛选 chips 全部+G/D/C/S/Z/N/V/Y。724 趟仅首末站如实标注。调图对比离线按开行日历，文案注明同包时刻不变、差异来自开行日。
- 交路保留联网（全 App 唯一联网处，api.rail.re/train、/emu，二进制中仅此域名）：原生时空图重画（时刻取离线包）、收录全部车次、当前高亮、本地缓存断网可看、收藏、车组号精确+车型模糊查系列。界面无 rail.re 字样。EMURoutingTracker 仓库无 LICENSE，仅参考功能、未抄代码。
- 关于页：途行 TrackGo、仅查询不售票、数据包版本/覆盖期、CC BY 4.0 署名一行（纯文字）、非官方声明。数据来源节已按用户要求删除，署名行是许可强制保留。
- 无内置/跳转网页：grep 无 WKWebView/WebKit/SFSafariViewController/openURL/外链 Link。
- 液态玻璃全 App：系统原生单层（iOS 26+ glassEffect/.glass/.glassProminent，iOS 16–25 ultraThinMaterial/bordered 回退），底栏系统原生。
- 构建：VitreaCard tietong-build 分支 commit b4ca409，CircleCI pipeline #21 success（Xcode 27.3/SDK 27.3）。验包：显示名途行/TrackGo、1.0.0 (2)、arm64、iPhone+iPad、iOS 16+、图标齐、离线包在包内。
- 未实测：真机离线查询/对比、玻璃视觉、交路模糊查返回结构、gunzip 真机首启。锦州北→北京朝阳包内 8 趟、2026-12-18 全开行（本地数据核对）。
- 下一版（已本地完成待推）：自画原创矢量动车组车头图标 EmuIcons.swift，覆盖 CRH1/2/3/5/6、CRH380、CR400AF/BF、CR300AF/BF、CJ+通用兜底，鼻型/风挡/色带区分，显示于交路车型行与车组查询。

## 下一版 1.0.0 (3) — 2026-12-18 自画动车组图标
- 自画原创矢量车头图标 EmuIcons.swift（不用 dreamrail 图）：CRH1/2/3/5/6、CRH380、CR400AF/BF、CR300AF/BF、CJ+通用兜底，鼻型/风挡/色带区分，交路车型行与车组查询显示。
- 构建：commit a7e2981 CircleCI pipeline #24 success，但 CFBundleVersion 仍为 2；升至 3 后 commit c8d8ae3，pipeline #27 success。
- 成品：~/workspace/your_files/Tuxing-1.0.0-unsigned.ipa（1,826,592 B，SHA256 6b4c73e310289ce5cfd9f7c3db17a5e70ef6f5afc1579be8bc02d75f7d818985），覆盖上一包。验包：途行/TrackGo、1.0.0 (3)、com.andytransport.tietong、arm64、iPhone+iPad、iOS 16+、trains.json.gz 750,118 B 在包内、二进制域名仅 api.rail.re、无 12306.cn/kyfw。无真机结论。

## 1.0.0 (4) — 2026-12-18 白底/实色修正
- 车次主页顶部查询卡浅色纯白底（深色深灰）；只关于页去液态玻璃改实色分组底；交路时空图容器改实色底（浅色白/深色深色）；交路图标题删「（原生重画）」只留「交路图」；关于页版本文字同步 1.0.0 (4)。
- 推送 commit bed69ba，CircleCI pipeline #28 success，但产物验包 CFBundleVersion 仍为 3、大小与 build 3 完全相同，疑似旧 checkout，触发重编后以新产物验包为准。无真机结论。
- 追加：站名选择页每行取消液态玻璃，改普通列表行实色底+分隔线，搜索框系统样式。
- 更正：commit bed69ba/73fbe76 误推到仓库根 app/（CI 实际编 tietong/ 子目录），pipeline #28/#29 产物仍为 build 3 旧代码；改按 tietong/ 路径重推后验包。
- 最终：按 tietong/ 路径重推 commit fcf555f，CircleCI pipeline #31 success，产物验包 1.0.0 (4)、1,825,784 B、SHA256 2681e5a31f12be7e6c542e6a3d3080011da004af9c5486fce57ac3b34069cd76，存 ~/workspace/your_files/Tuxing-1.0.0-unsigned.ipa；二进制无「原生重画」、域名仅 api.rail.re。误推根文件已删除（分支头 1d5e234）。无真机结论。

## 1.0.0 (5) — 2026-12-18 大幅削减液态玻璃
- 用户「去掉这么多玻璃」：全部卡片改实色（ttSolidCard：secondarySystemGroupedBackground 浅色白/深色深灰+分隔线细边），删 ttGlassCard 定义；卡内控件（站名钮/日期行/交路输入框/交路图容器）改 ttInnerCard 浅灰实色（systemGroupedBackground）与外卡区分。查询卡、调图入口卡、离线卡、结果卡、详情卡、交路卡、空结果卡、对比分组卡全实色；站名行/关于页此前已实色。
- 玻璃只剩小控件：筛选胶囊（glassEffect tint）、查询/开始对比/交路查询主按钮（.glassProminent）、交换/收藏圆钮（.glass circle）、重置筛选/展开收起小按钮（.glass），底栏系统原生。grep glassEffect/.glass/ultraThinMaterial 仅 Views.swift 样式定义 4 处。
- 构建：commit 61e5cc4（tietong/ 子目录三文件），CircleCI pipeline #38 success。成品 1,815,894 B，SHA256 04bf75a819ec21c30be0fb9840c0be1fd4fef2879cb510e517a7ad778ef8cf98，验包 1.0.0 (5)、途行、com.andytransport.tietong、arm64、iPhone+iPad、iOS 16+、离线包 750,118 B、域名仅 api.rail.re。无真机结论。

## 1.0.0 (6) — 2026-12-18 规划图页
- 底栏加「规划图」tab（车次/交路/规划图/关于）。规划图页 PlanMapViews.swift：PhotosPicker 相册选图，原图文件只存 App 沙盒 Documents/planmap/planmap-image，不上传、不进包（未下载用户 JderR 图/百度网盘内容）；UIScrollView+UIImageView 双指缩放、拖动平移、双击放大/还原；工具栏更换/删除（删除有确认，只删本机副本）；空状态「从相册选择规划图」+选图按钮；底部显示原图尺寸/大小。实色风格，按钮小控件玻璃。Info.plist 加 NSPhotoLibraryUsageDescription，关于页版本同步 1.0.0 (6)。
- 超大图取舍：用户原图 PNG 24014×19347、22.1MB（464MP），全分辨率解码约 1.9GB 必闪退；显示降采样长边 8192（解码约 216MB），放大站名约原图 1/2.9 清晰度；12288 长边约 486MB 风险太高未取，未做 CATiledLayer 分块。原图文件完整保留本地。
- 构建：commit 134b269（规划图页五文件）+ 0b7f761（降采样 8192），VitreaCard tietong-build 分支 tietong/ 子目录，CircleCI pipeline #46 success。成品 ~/workspace/your_files/Tuxing-1.0.0-unsigned.ipa 1,862,620 B，SHA256 4b690246b5d83bba78fca2dd99588d34a9463d0cbead7e8fc77772d153fdde34。验包：途行、1.0.0 (6)、com.andytransport.tietong、arm64、iPhone+iPad、iOS 16+、离线包 750,118 B、域名仅 api.rail.re、无 12306.cn/kyfw、二进制含「规划图」与 PhotosUI。无真机结论：选 22MB 原图导入耗时/内存、缩放流畅度、站名清晰度待真机。

## 1.0.0 (7) — 2026-12-18 车次号输入查询 + 同城替代站
- 车次主页加「按车次号查询」卡：输入不分大小写自动大写，精确命中进详情（全部停站/类型/交路区），部分号（如 G2）给候选列表（精确排第一、总数提示），查不到如实提示离线包无此车次；详情加所选日期不开行/超出覆盖期提示。
- 调图对比页加可选车次号：填了只对比这一趟两日期开行/不开行与图定时刻并给结论，可进全部停站；候选点选填入；不填保持站到站对比不变。
- 同城替代站：站到站无直达时结果页分组「同城其他站有车」，有直达时下方折叠「同城其他站补充」入口；调图对比两日期都无车时同理提示。地区归属按站名城市前缀推断（锦州北->锦州、北京朝阳->北京，代码注明口径），北京人工补充清河/大兴机场；推断不到不硬凑。每趟标明实际出发/到达站，可点进详情（详情按实际站）。离线包数据复核：锦州南->北京朝阳 2026-12-18 无直达，同城组合（锦州/锦州北/锦州南 × 北京各站）有车。
- 构建：commit 8f96f93（tietong/ 子目录四文件 Views/OfflineData/Info.plist/RoutingViews），CircleCI pipeline #53 success。成品 ~/workspace/your_files/Tuxing-1.0.0-unsigned.ipa 1,934,373 B，SHA256 5f92480900af42e4c983cfa568340541b509013316436d5b8418d1f88df32864。验包：途行、1.0.0 (7)、com.andytransport.tietong、arm64、iPhone+iPad、iOS 16+、离线包 750,118 B、二进制含「按车次号查询/同城其他站有车/车次号（可选）」、域名仅 api.rail.re、无 12306.cn/kyfw。无真机结论。

## 1.0.0 (8) — 2026-12-18 底色改 iOS 设置同款
- 用户发系统设置截图「app底色改成和设置一样」：全 App 页面底 systemGroupedBackground（浅色浅灰 #F2F2F7/深色黑，ttPageBackground 加到车次主页/结果/详情/调图对比/对比结果/交路/关于/站名选择，规划图原已此色），卡片 secondarySystemGroupedBackground（浅色纯白/深色深灰）并去掉分隔线细边，卡内控件改 tertiarySystemGroupedBackground 与白卡区分，站名/关于列表隐藏默认底透出分组底。小控件玻璃保留，未动功能数据。
- 构建：commit 98c5031（tietong/ 子目录 Views/RoutingViews/Info.plist），CircleCI pipeline #54 success。成品 ~/workspace/your_files/Tuxing-1.0.0-unsigned.ipa 1,931,048 B，SHA256 12e956f12beaf83e082635eb148a8215161e36459e1eb50cb944d20c55609f47。验包：途行、1.0.0 (8)、com.andytransport.tietong、arm64、iPhone+iPad、iOS 16+、离线包 750,118 B、域名仅 api.rail.re、无 12306.cn/kyfw。无真机结论。

## 1.0.0 (9) — 2026-12-18 同城替代站人工补表
- 用户确认补上：manualCityExtras 并入审计补表（workspace/proactivity/tuxing-same-city-audit/manual-city-extras.md）22 站：北京亦庄、武汉汉口/武昌、深圳福田/光明城、成都天府机场/双流机场/犀浦、重庆沙坪坝、南京仙林/江宁、天津滨海/滨海北/军粮城北、上海南翔北/安亭北、杭州临平南、郑州新郑机场、青岛红岛、福州长乐东、济南大明湖、石家庄正定机场（清河/大兴机场原在表内）。22 站逐字核对离线包站表全部存在，无缺站硬加。不改查询逻辑。
- 离线包复核（2026-12-18）：汉口->北京西 6 趟、武昌->北京西 13 趟；福田->广州南 19 趟、光明城->广州南 13 趟（深圳->广州南无直达，同城组可带出）。
- 构建：commit ea9f844（tietong/ 子目录 OfflineData/Info.plist/RoutingViews），CircleCI pipeline #59 success。成品 ~/workspace/your_files/Tuxing-1.0.0-unsigned.ipa 1,932,816 B，SHA256 f90dc01dace139acede72833f8a8410f486eebb81961af0901650c56c1033dae。验包：途行、1.0.0 (9)、com.andytransport.tietong、arm64、iPhone+iPad、iOS 16+、离线包 750,118 B、二进制含补表站名、域名仅 api.rail.re、无 12306.cn/kyfw。无真机结论。

## 1.0.0 (10) — 2026-12-18 规划图多图列表 + 地图页（线网+车次高亮）
- 规划图改多图列表：PhotosPicker 多选添加（最多 20 张/次），每张原图只存沙盒 Documents/planmap/<id>.img + 缩略图 + index.json，不上传不进包（JderR/china-emu 图未塞包）；列表缩略图+名称+尺寸/大小，点进全屏双指缩放拖动双击还原（降采样长边 8192 口径不变）；左滑/长按删除（确认，只删本机）与重命名；旧单图 planmap-image 首次打开迁移为列表第一张「规划图」，成功后删旧文件。
- 地图页（底栏车次/交路/规划图/地图/关于）：Apple MapKit（中国区底图高德数据，不接高德 SDK、不用轻地铁 Key）。坐标表 StationCoords.swift 取上游 GTFS stops.txt（OSM，CC BY），3,293 站与离线包按电报码+站名逐字核对全部对齐、无缺站；WGS-84→GCJ-02 标准转换后打点。搜索站名定位打点，标注显示站名，卡片可设为出发/到达并跳车次页；默认锦州北；定位可选（按钮请求权限，Info.plist 加定位用途说明）。
- 全国线网：离线包全部车次相邻停站段运行时去重 9,932 段，自定义 MKOverlayRenderer 淡蓝垫底绘制（按可见区域裁剪、线宽随缩放），不塞 shapes 数据（上游 shapes 未压缩 343MB 太大未取）；界面小字「线路为站间连线示意」。线段运行时生成无额外数据文件，包增量主要坐标表，IPA 1,932,816→2,091,187 B（+158,371 B）。
- 车次高亮：详情页加「在地图查看」，跳地图页橙色粗线画该车次全部停站连线+停站圆点标注（点开显示站名），全国线网淡色垫底，自动缩放至全程，卡片可清除高亮；无坐标停站跳过并注明（现坐标全齐，正常为 0）。
- 构建：commit a2dc730（八文件）CircleCI pipeline #64 编译失败（location.coordinate onChange 需 Equatable），修复 commit 0a62535，pipeline #65 success。成品 ~/workspace/your_files/Tuxing-1.0.0-unsigned.ipa 2,091,187 B，SHA256 7d9eeff8f3ce55232359c0e3cbfc7d251b9e37781c1c27a3794c2daa01bb7752。验包：途行、1.0.0 (10)、com.andytransport.tietong、arm64、iPhone+iPad、iOS 16+、离线包 750,118 B、域名仅 api.rail.re、无 12306.cn/kyfw、二进制含「线路为站间连线示意」与 MapKit。无真机结论：多图导入/迁移、地图打点偏移、线网流畅度、车次高亮待真机。

## 1.0.0 (11) — 2026-12-18 调图疑似改号 + 开屏页
- 调图对比单车次：调图后不开行时在「调图后开行、调图前不开行」新增车次里找疑似改号候选（始发终到相同、发到时刻各差 <=60 分、停站序列相近，综合分排序最多 3 个），显示「疑似改号为 XXX」+依据（始发终到/时刻差/共同停站），可点进候选详情；无候选如实「未找到疑似改号」。措辞疑似不写死。站到站对比疑似改号配对放宽为始发终到相同+本站发到各差 <=30 分贪心配对，行可点进详情并标依据。离线包复核：C6191（成都东→重庆西，12-18 开行 12-25 不开）候选 G5421 发到时刻全同、停站全同；C6163→C35、G9256→G7018 同理；C2349 无候选。
- 开屏页：系统 LaunchScreen 改 systemBackground（浅色白/深色黑）+居中图标（AppIcon1024.png，96pt）+下方 TrackGo；App 内同版式开屏 overlay 停留约 1 秒淡出进主页，无广告无跳转。
- 构建：commit ed469c9（tietong/ 子目录六文件 OfflineData/Views/TietongApp/LaunchScreen.storyboard/Info.plist/RoutingViews），CircleCI pipeline #66 success。成品 ~/workspace/your_files/Tuxing-1.0.0-unsigned.ipa 2,121,466 B，SHA256 420071a0440a9246dacb74c238e41eb4aee8bad8a1c00fe0adb99a0385563f60。验包：途行、1.0.0 (11)、com.andytransport.tietong、arm64、iPhone+iPad、iOS 16+、离线包 750,118 B、LaunchScreen.storyboardc 在包内且 nib 含 TrackGo、二进制含「疑似改号为/未找到疑似改号」、域名仅 api.rail.re、无 12306.cn/kyfw。未动 ~/workspace/tuxing-live/。无真机结论：开屏深浅色衔接/停留时长、改号候选真机显示待验。

## 1.0.0 (12) — 2026-12-18 修开屏卡顿
- 用户真机反馈「开屏图会卡一下」。根因：TietongApp.init() 在主线程同步触碰 OfflineData.shared，首帧前完成离线包 gunzip（750KB→约2.9MB）+JSON 解析 12,127 趟+建索引；且 TabView 在开屏 overlay 下同时构建各页。坐标表/线网段为 lazy static，首次进地图才生成，不在开屏路径，但一并预热。
- 修法：删 init 同步加载；开屏先单独出（TabView 数据就绪后才构建），.task 后台 detached 预加载 OfflineData+坐标表+线网 9,932 段，主线程只跑开屏与淡出；开屏最短停留约 0.6 秒（原固定 1 秒），数据慢时等就绪再进。开屏版式不变（浅白/深黑+图标+TrackGo）。
- 构建：commit 94505d5（tietong/ 子目录三文件 TietongApp/Info.plist/RoutingViews），CircleCI pipeline #67 success。成品 ~/workspace/your_files/Tuxing-1.0.0-unsigned.ipa 2,124,419 B，SHA256 6c8a55ae9375f65ea2a337e57bd1920593054a2d8d49dd52c8b702202d94b5c7。验包：途行、1.0.0 (12)、com.andytransport.tietong、arm64、iPhone+iPad、iOS 16+、离线包 750,118 B、LaunchScreen nib 含 TrackGo、域名仅 api.rail.re、无 12306.cn/kyfw。未动 ~/workspace/tuxing-live/。无真机结论，不称已修好；真机看开屏是否还卡、进主页时长。

## 1.0.0 (13) — 2026-12-18 修同名站漏车 + 机场站同城组
- 审计（workspace/proactivity/tuxing-duplicate-stations-audit/audit.md）：离线包 25 个站名各有两个电报码下标，stationIndexByName 后写覆盖，query 只取最后一个下标，停在另一个码下的车查不到（被遮停靠记录 4,137 条）。修法不改数据包：stationIndicesByName 一对多，query 出发/到达全部同名下标取并集、候选车次去重；searchStations 同名只显示一个；station(named:) 取第一个；疑似改号共同停站改按站名算；地图线网段按 canonicalStationIdx 归一去重（坐标两码相同，打点/详情停站按站名不受影响）。调图对比/同城替代走同一 query 一并修复。
- 机场站补同城组（manualCityExtras，9 站逐字核对离线包站表全部存在）：广州白云机场北/白云机场东、武汉天河机场、重庆江北机场、三亚凤凰机场、徐州观音机场、银川河东机场、南宁吴圩机场、兰州中川机场东。海口市郊站（美兰/长流/秀英/城西/明珠）按审计口径待用户定，本批未归组。
- 离线包复核（2026-12-18，按 App 查询判定逻辑）：成都东→重庆西 0→64 趟、重庆西→成都东 68、贵阳北→成都东 45、沈阳北→北京 14、福州→厦门 25、锦州北→北京朝阳仍 8。
- 构建：commit 77472bf（tietong/ 子目录四文件 OfflineData/StationMapViews/Info.plist/RoutingViews），CircleCI pipeline #77 success。成品 ~/workspace/your_files/Tuxing-1.0.0-unsigned.ipa 2,126,472 B，SHA256 7a6a59747a9dfbe30381338e808d37b9faef41745cb404a5e427020299cdd156。验包：途行、1.0.0 (13)、com.andytransport.tietong、arm64、iPhone+iPad、iOS 16+、离线包 750,118 B、二进制含机场站名、域名仅 api.rail.re、无 12306.cn/kyfw。未动 ~/workspace/tuxing-live/。无真机结论，不称已修好；真机看成都东→重庆西是否出 64 趟、站名搜索同名只出一个。

## 1.0.0 (14) — 2026-12-18 修开屏闪一下/跳一下
- 用户真机反馈 (13) 开屏闪/跳（(12) 已修卡顿）。根因三处：① App 内开屏 VStack 在安全区内居中再 offset(y:-36)，LaunchScreen 按全屏居中，图标/文字位置差约 12.5pt（iPhone 安全区上下不对称），系统开屏切 App 内开屏时上跳；② LaunchScreen 图标方角（imageView 无圆角），App 内圆角 22 裁切，形状闪变；③ dataReady 与 showSplash 同一动画交叉淡入/淡出，TabView 首帧构建叠加闪烁。
- 修法：App 内开屏改 GeometryReader 忽略安全区全屏绝对定位，图标中心=全屏中心 y-36（96x96）、文字框高 34 中心=y+45（图标底+16 间距），与 storyboard 约束逐项相同，字号 28 semibold、systemBackground 白/黑底不变；新烘焙圆角透明角图标 SplashIcon.png（288x288，圆角 22pt@3x，icon/splash-288.png.b64 入仓、build.sh 解码进包），LaunchScreen 与 App 内共用同一文件；过渡改两段式：TabView 先在不透明开屏下构建+80ms 首帧布局，再只淡出开屏一层（0.25s），淡完移除，不交叉淡入。
- 构建：commit ae6204d（tietong/ 子目录六文件 TietongApp/LaunchScreen.storyboard/Info.plist/RoutingViews/build.sh/icon/splash-288.png.b64），CircleCI pipeline #89 success。成品 ~/workspace/your_files/Tuxing-1.0.0-unsigned.ipa 2,236,039 B，SHA256 3231653475403c47be1feb9dac9b18a566662dae0d825058d9586a7837655c6b。验包：途行、1.0.0 (14)、com.andytransport.tietong、arm64、iPhone+iPad、iOS 16+、离线包 750,118 B、SplashIcon.png 288x288 透明角在包内、LaunchScreen nib 含 SplashIcon/TrackGo 无 AppIcon1024、二进制含 __splashOpacity 新代码、域名仅 api.rail.re、无 12306.cn/kyfw。未动 ~/workspace/tuxing-live/。无真机结论，不称已修好；真机看开屏是否还闪/跳、深浅色各一次。

## TestFlight 1.0.0 (15) — 2026-12-18
- App 记录「途行 TrackGo」Apple ID 6848956315（「途行」名称被占），Bundle com.andytransport.tietong，SKU tuxing-100。Bundle ID/描述文件 Tuxing App Store 已建（有效期至 2027-12-14）。
- (14) 上传三次失败：缺 DT* 键/UIRequiredDeviceCapabilities、缺 Assets.car 图标目录与嵌套 CFBundleIconName、缺 CFBundleSupportedPlatforms（该次构建 14 已 INVALID）。修法：build.sh 加 actool 生成 Assets.car（CircleCI pipeline #90，commit b6f70f4），Info.plist 补 DT*（Xcode 27.3）、arm64、iPhoneOS、ITSAppUsesNonExemptEncryption=false、嵌套 CFBundleIconName，构建号升 15 重签上传。
- 1.0.0 (15) 处理 VALID，2027-03-17 22:19 (UTC-7) 过期。内部组「内部」（自动分发全部构建）账号本人已加（INVITED）；外部组「外部测试」公开链接 https://testflight.apple.com/join/w8nMa48s 已启用，(15) 已加入并提交 Beta 审核 WAITING_FOR_REVIEW。审核联系人/反馈邮箱复用轻地铁同套，隐私政策 URL 无（轻地铁 beta 本地化亦无，未编造）。正式版未提交。

## TestFlight 1.0.0 (16) — 2026-12-18 Duo/iPad 宽屏适配
- 用户确认做 Duo/iPad 宽屏适配并按 Duo 规范图（左安全距离 20pt、右保留 84pt 控制栏/状态栏区由系统安全区避让；折叠竖屏 466x678 安全区 382x644、展开横屏 951x669 安全区 867x635 左右平铺对半、折叠横屏 678x466、展开竖屏 669x951 类 iPad 底部 tab+顶右状态区避让）。
- 实现：内容限宽居中 ttReadableWidth（左补至 20pt）；车次主页卡片、结果/同城补充、详情停站+交路改 adaptive 网格（min 300，展开横/竖双列、折叠/iPhone 单列）；底栏 iOS 18+ sidebarAdaptable 系统原生；交路时空图按容器宽度放大（上限 4pt/分钟，窄屏原 1.6 横滚）；规划图/关于列表限宽；开屏居中与玻璃口径不变。iPhone/iPad 按宽度判定不受误伤。
- 构建：commit dd535bb+b8cdd65 推 VitreaCard tietong-build 分支 tietong/ 子目录五文件，CircleCI pipeline #93 success。未签名包 ~/workspace/your_files/Tuxing-1.0.0-unsigned.ipa 3,872,443 B SHA256 da5ef8486c8e857dfe0817f642ff4e205640f7186daee0fbab845e098bea6de4；验包途行 1.0.0 (16)、com.andytransport.tietong、Assets.car 在包、域名仅 api.rail.re、无 12306.cn/kyfw。签名包 ~/workspace/tietong/Tuxing-1.0.0-16-signed.ipa 3,910,028 B。
- 上传处理 VALID，2027-03-17 22:37 (UTC-7) 过期（北京时间 2027-03-18 13:37）。内部组「内部」已含 16（自动分发）；外部组「外部测试」已加入 16、公开链接 https://testflight.apple.com/join/w8nMa48s，但 Beta 审核提交被拒 422 ANOTHER_BUILD_IN_REVIEW——(15) 仍在 Beta 审核中，同 train 只能一版在审，须等 (15) 审核完成后再提交 (16)。无真机/模拟器结论，不称已适配好。
