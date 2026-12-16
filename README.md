# Sway · 自由拉花（Latte Art Studio for iPhone & Apple Watch）

**Sway** 是一款原生 **iOS + watchOS** 实时咖啡拉花模拟与手法跟练应用（当前版本 `1.6 · Build 54`），基于自研 **Metal 2D 流体着色器内核** 构建，支持触屏控流练习、Apple Watch 腕部姿态联动倒奶、外观与杯具实时预览，以及 39 杯收录作品的分解回放与分段实操复盘。

![外观与杯具实时切换](docs/appearance-coffee-matcha.png)
![手法课程、练习复盘与作品架](docs/practice-review-gallery.png)

## 核心特性

- **实时 Metal 流体拉花引擎（`Core/LatteFluidEngine.swift`）**：在 GPU 上实时模拟高/低壶位入奶位移、横摆推流、杯壁边界与收细穿心；融合 MacCormack 往返输运误差修正以保留清晰叶脉与咖啡缝。
- **外观与杯具顶层抽屉**：6 种饮品基底（咖啡、抹茶、摩卡、焙茶、香芋、红茶）、3 档烘焙深度、6 种杯具材质（白瓷、黑陶、暖陶、青瓷、玻璃、纸杯）与深浅主题切换，切换时直接露出上方杯面实时预览。
- **作品参考与手法跟练（`Phone/RecordedPractice.swift`、`Phone/MotionPractice.swift`）**：
  - 内置 **39 杯**可回放与整杯跟练的拉花作品（覆盖经典花型、花草植物、动物、风景、星象与圣诞主题）。
  - 提供 **7 门经典课程**与 **30 项分解动作练习**，以及实操模式分段复盘（对比示范与实操的平均壶高、平均流量、出奶时长和杯面轨迹）。
- **Apple Watch 腕控联动（`Wrist/`）**：持空杯佩戴手表即可通过前臂自然抬放连续控制虚拟壶高、倾杯出奶与扶正收流，支持「只试落点」与短暂离开前台 45 秒内无感恢复。
- **多格式导出与复盘**：支持成品 PNG、循环拉花 GIF，以及可再次导入回放的单杯 `.swaypour` 动作文件。

## 工程结构

| 目录 / 文件 | 说明 |
| --- | --- |
| `PourLab.xcodeproj` | Xcode 工程（`PourLab` iPhone 主应用 + 内嵌 `PourWrist` Apple Watch 应用） |
| `Core/` | Metal 2D 拿铁流体物理内核（`LatteFluidEngine.swift`） |
| `Phone/` | SwiftUI 主界面、外观抽屉、控流输入、跟练引导、复盘对比、作品架与资源包 |
| `Wrist/` | Apple Watch 动作采集、相对抬壶算法（`RelativeLift.swift`）与 WatchConnectivity 同步 |
| `Shared/` | 手机与手表共享通信数据结构 |
| `Checks/` | 离线命令行流体、姿态与回归检查脚本（macOS Metal 可直接复现） |
| `UITests/` & `WristUITests/` | 界面布局与交互回归测试 |
| `ThirdParty/PourMyFriends/` | 上游 MIT 许可着色器参考与完整版权声明 |

## 本地构建与运行

1. 环境要求：macOS + Xcode 16+（支持 Metal 的模拟器或实体 iPhone / Apple Watch）。
2. 用 Xcode 打开 `PourLab.xcodeproj`，在 Signing & Capabilities 中选择自己的 Apple Development Team 并按需设置 `POUR_BUNDLE_ID`。
3. 选择 `PourLab` Scheme 构建运行到 iPhone 模拟器或真机。
4. 离线引擎与手势回归检查详见 [开始使用.txt](开始使用.txt) 与 [功能对照.md](功能对照.md)。

## 开源许可与致谢

- 流体输运误差修正与推流核参考并移植自 Guy Ettinger 的 [PourMyFriends](https://github.com/guyettinger/PourMyFriends)（MIT License），原始着色器与 MIT 声明完整保留于 `ThirdParty/PourMyFriends/` 及 `Phone/PourMyFriends-Notice.txt`。
