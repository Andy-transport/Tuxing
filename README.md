# 途行 TrackGo

途行 TrackGo 是一款 SwiftUI 原生 iOS 应用（iPhone + iPad，最低 iOS 16），用于查询全国铁路车次时刻与动车组交路。仅供查询，不售票、不登录 12306、无内置网页与外链。

## 功能

- **车次查询（离线）**：预置全量列车时刻数据包（12,127 趟、3,293 站，覆盖 2026-12-01 至 2027-03-06），站到站查询、按车次号查询、同城替代站提示，全部离线可用，不连 12306。
- **调图对比（离线）**：对比两个日期的车次变化——新增、取消、时刻变更、疑似改号；也可输入单个车次号对比调图前后的开行情况。
- **交路查询（联网）**：按车次号或车组号查询动车组交路，交路图为 App 原生重画的时空图，收录该交路全部车次；结果缓存在本机，断网可看。这是全 App 唯一联网处。
- **规划图**：从相册选入铁路规划图等图片，多图列表管理，只存 App 本机沙盒，不上传。
- **地图**：Apple MapKit 底图，车站打点、全国站间连线示意、单趟车次线路高亮。

界面为系统原生单层液态玻璃小控件 + 实色卡片（iOS 26 玻璃 API，低版本系统材质回退）。

## 数据来源与许可

- 离线时刻数据：[wensimehrp/chinese-railway-gtfs](https://github.com/wensimehrp/chinese-railway-gtfs)（中国铁路时刻表 GTFS），以 **CC BY 4.0** 协议发布；本仓库的离线包为格式转换后的改编版本（剔除 shapes、字段重排），以 `app/trains.json.gz.b64` 形式进仓，构建时由 build.sh 解码还原为 trains.json.gz，署名与许可原文见 `offline-pack/README.md` 与 `offline-pack/LICENSE.upstream.txt`。车站坐标来自 OpenStreetMap。
- 时刻为图定时刻，非实时；临客、停运、晚点以 12306 为准。数据包不含余票与票价。
- 交路数据为车迷社区整理，App 内原生重绘，不使用原始图片。

## 构建

无 Xcode 工程，裸 `swiftc` 编译未签名 IPA：

```bash
bash build.sh   # 需要 macOS + Xcode（CI 使用 Xcode 27.3）
```

产物在 `artifacts/Tuxing-1.0.0-unsigned.ipa`，需自行签名安装。CI 配置见 `.circleci/config.yml`（CircleCI macOS，push 触发编译并存档产物）。

目录结构：

- `app/` — Swift 源码、Info.plist、LaunchScreen、本地化、离线包 base64 副本
- `icon/` — App 图标与开屏图（PNG + base64）
- `offline-pack/` — 离线数据包、来源说明与上游许可原文
- `build.sh` — 编译脚本（含 actool 生成 Assets.car）

签名材料（证书、描述文件、API 密钥）不进仓库。

## 开源许可

本仓库代码以 [MIT 许可](LICENSE) 开源，Copyright (c) 2026 Andy-transport。以下内容**不在 MIT 授权范围内**：

- **离线时刻数据**：`app/trains.json.gz.b64` 与 `offline-pack/` 中的数据改编自 [wensimehrp/chinese-railway-gtfs](https://github.com/wensimehrp/chinese-railway-gtfs)，仍以 **CC BY 4.0** 发布，使用时须按该协议署名；车站坐标 © OpenStreetMap contributors。
- **交路数据**：联网查询的交路数据来自 api.rail.re，权利归原站所有，本仓库不对其授权；请勿滥用调用（高频抓取、绕过缓存等），fork 后请评估自己的调用量。
- **图标与名称**：`icon/` 中的 App 图标、开屏图以及「途行 TrackGo」名称不在 MIT 授权范围内，fork 时请更换为自己的图标与名称。

Fork 构建前请把 Bundle ID `com.andytransport.tietong` 改成你自己的，并自备签名材料（证书、描述文件不进仓库）。

注：本仓库为途行 1.0.0 (16) 的源码快照，后续版本尚未同步至此。
