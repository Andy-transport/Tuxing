# 途行 TrackGo 离线全量列车时刻数据包

## 文件

- `trains.json.gz`：App 用紧凑包，750,118 B（约 733KB）；解压后 JSON 2,935,441 B。
  SHA256 `56ee93aab92effec82344a04dbe96204f2e5fb4c5680173608ef1dbd34fa45b5`
- `LICENSE.upstream.txt`：上游仓库 LICENSE 原文。

注：上游原始包 `output_gtfs.zip`（约 111MB，其中 `shapes.txt` 未压缩 343MB）
与解压目录 `gtfs/` 不进本仓库，需要时按下方来源链接从上游 release 下载；
原始包 SHA256 `298832afb6ca1d689100c3c0b98bf2e9704c306abf06ac3eddd1b1aa5cd6383a`。

## 来源与许可

- 来源：GitHub `wensimehrp/chinese-railway-gtfs`（中国铁路时刻表 GTFS），
  release `gtfs-20261216-154649`，下载地址
  https://github.com/wensimehrp/chinese-railway-gtfs/releases/latest/download/output_gtfs.zip
- 上游 README 原文：「本仓库的 GTFS 数据以 CC BY 4.0 协议发布」；
  「GTFS 数据每日更新一次。可以在 Releases 中下载数据。车站坐标来自 OpenStreetMap。
  运行数据采用 RailGo-Parser 获取」
- 许可：CC BY 4.0。LICENSE 第 3(a)(1) 条原文要求（节录）：

  > If You Share the Licensed Material (including in modified form), You must:
  > retain … identification of the creator(s) of the Licensed Material and any
  > others designated to receive attribution …; a copyright notice; a notice
  > that refers to this Public License; a notice that refers to the disclaimer
  > of warranties; a URI or hyperlink to the Licensed Material to the extent
  > reasonably practicable; indicate if You modified the Licensed Material …;
  > and indicate the Licensed Material is licensed under this Public License,
  > and include the text of, or the URI or hyperlink to, this Public License.

  即：分发（含改编后）必须保留作者署名、版权声明、许可声明与免责声明、
  原始材料链接，并标明做过修改。本包是改编格式（剔除 shapes、字段重排），
  App 内须保留一行署名，例如：
  「离线时刻数据：wensimehrp/chinese-railway-gtfs，CC BY 4.0，已做格式转换」
  并附仓库链接（不可点击的文字亦可，链接更稳妥）。

## 版本与计数（以实际文件为准）

- feed_info：publisher `wensimehrp (Jeremy Gao)`，feed_version `20261216`，
  服务期 2026-12-01 至 2027-03-06。
- trips 12,127（车次号无重复）；routes 12,127；stops 3,293；
  stop_times 111,722；calendar_dates 18,294 行、528 个 service_id，
  全部 exception_type=1（无 calendar.txt，开行日全在 calendar_dates）。
- 车次前缀分布：G 4,518 / C 2,669 / D 2,584 / V 1,138 / S 910 / Z 172 / N 119 / Y 17。
  无 K/T/纯数字车次——2026-11-25 普速车次重排后原 T 改 N、原 K 及无字头改 V，
  数据集为新车次口径。
- 每趟平均停站 9.2 站；724 趟只有 2 个停站记录（多为直达车只记首末站，
  如 Z16 哈尔滨→北京仅 2 站），中间站时刻缺失时不要补造。

## 字段说明（trains.json.gz）

```json
{
  "meta": { "source": "...", "license": "CC BY 4.0", "feed_version": "20261216",
            "feed_start": "20261201", "feed_end": "20270306",
            "calendar_base": "20261201", "calendar_days": 96,
            "train_count": 12127, "station_count": 3293, "stop_time_count": 111722 },
  "stations": [["JFT", "锦州北"], ...],          // [电报码, 站名]，下标即 stationIdx
  "services": { "S16": "0101..." },              // 96 位 0/1 串，自 calendar_base 起逐日，1=开行
  "trains": [{
    "c": "G21", "t": "高速动车组",
    "from": "北京南", "to": "上海虹桥", "svc": "S16",
    "stops": [[stationIdx, 到达分钟, 出发分钟], ...]  // 按站序；分钟为开行日 00:00 起算，可 >1440（次日）
  }]
}
```

- 类型 `t` 按首字母映射：G 高速动车组 / D 动车组 / C 城际动车组 / Z 直达特快 /
  N 特快 / V 快速 / S 市郊 / Y 旅游。
- 时刻显示：分钟 % 1440 为钟点，分钟 / 1440 为第几天（0=当日，1=次日）。
  始发站到达=出发、终到站出发=到达（源数据如此）。
- 开行判断：`services[svc][日期 - 2026-12-01 的天数] == '1'`；
  超出 2026-12-01..2027-03-06 无数据，应提示数据包过期并引导更新，不要默认每日开行。
  注意部分 service 只在特定日期开行（如 S16 在 96 天里只开 27 天）。

## 更新方式

上游每日更新 release（README 原文），调图后服务期随之滚动。更新流程：
重新下载 latest 的 output_gtfs.zip → 剔除 shapes → 按上表字段重转 trains.json.gz
→ 校验 feed_version/服务期与抽查车次 → 替换 App 内置包或下发数据包更新。
建议 App 显示数据包版本与服务期，过期时提示。

## 已知限制

- 图定时刻，非实时：临客加开、停运、晚点、调图临时调整不在内，以 12306 为准。
- 不含余票、票价、席别、车型/车组/交路；离线只能查时刻，余票票价仍需联网。
- 部分车次停站不全（724 趟仅首末站）；查不到中间站不等于不停靠。
- 服务期外（2027-03-06 后）无开行日历，必须更新数据包。
- 车站坐标（OSM/WGS84）本包未收录；如需地图/附近站另行取 stops.txt 坐标。
