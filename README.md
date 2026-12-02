# 苏州漫游

一款以地图为首页的原生 iPhone App。在同一片街区切换水墨、科幻和写实画风，或用左上角的年代切换查看古地名、人物和作品。点街巷任意位置，加入自己的路线，边走边记。当前收录苏州古城至虎丘的 19 处访古地点，跨唐、北宋、南宋、元、明、清，共 30 段时期记录。

## 打开原生 App

用 Mac 上的 Xcode 打开 [SuzhouWalk.xcodeproj](ios/SuzhouWalk.xcodeproj/)，选择 iPhone 模拟器并按 ⌘R。首屏可浏览古城全图，左上角地点数可打开本时期的地点目录。点「编辑路线」可从城南、城东、城西或山塘至虎丘的主题行程开始，自行增删站点。[运行与真机安装](ios/README.md#运行)

## 在 Windows 预览

盘门与虎丘云岩寺塔有独立的立体场景。选择「历代」，在地图点建筑缩影，再点「走进立体场景」，可在 iPhone 上旋转、缩放或复位。场景中的行人与街坊是原创意象模型。Windows 预览显示同一组模型的静态视图。

Windows 本机打开 [新版地图预览](previews/city-map.html)。右上切画风，左上选南宋或明，再打开「古今对照」并拖动滑块。任点一个位置加入路线，点路线名称检查顺序。点「访古地点」可以跳到具体园林或城门。预览含古城至虎丘约 58 平方公里范围内的离线矢量建筑、水系和道路，写实模式使用彩色街图。iOS 工程使用 MapKit 混合影像、系统定位、附近地点查询和步行路径服务。

## 从哪里打开

**Windows / VS Code**　在 VS Code 的「文件 → 打开文件夹」里选择本仓库根目录，即可同时看到工程、资料和计划。

**GitHub 编译检查**　在 Actions 页选择「iOS simulator build」，点击「Run workflow」，即可在 GitHub 的 macOS 环境编译模拟器版本。真机安装另需开发者签名。

**Mac / Xcode**　把整个项目复制或检出到 Mac 后，打开 [SuzhouWalk.xcodeproj](ios/SuzhouWalk.xcodeproj/)。iPhone 原生代码、史料和古图都在 [ios](ios/)。

## 项目清单

| 要办的事 | 从这里开始 |
|---|---|
| 看进度、优先级、八周计划和下一项验收 | [开发计划](docs/开发计划.md) |
| 选地点、核史料、编写分支奇遇 | [内容与奇遇指南](docs/内容与奇遇.md) |
| 改人物、作品、朝代故事或奇遇选项 | [地点资料](ios/SuzhouWalk/places.json) |
| 改地图、时间轴或行程列表 | [地图主页](ios/SuzhouWalk/WalkHome.swift) |
| 改地图画风、定位、路线和地点面板 | [地图模型与定位](ios/SuzhouWalk/MapTools.swift) · [地点和路线面板](ios/SuzhouWalk/MapPanels.swift) |
| 改地点阅读页或奇遇界面 | [史料详情](ios/SuzhouWalk/StoryView.swift) · [奇遇页](ios/SuzhouWalk/EncounterView.swift) |
| 查数据字段、行程与手记的保存方式 | [数据模型](ios/SuzhouWalk/Place.swift) · [App 入口和本地记录](ios/SuzhouWalk/SuzhouWalkApp.swift) |
| 找古地图原件、图标和授权 | [资源目录](ios/SuzhouWalk/Assets.xcassets/) · [图源说明](ios/README.md#内容来源) |
| 在 Windows 验证这次改动 | [本地检查脚本](scripts/check_project.py) |
| 在 Mac 编译、装机，按步骤验收 | [iOS 运行与验收](ios/README.md) |
| 回看早期太湖与古城网页草图 | [旧网页原型](suzhou-walk/README.md) |

## 运行第一项检查

在项目根目录的终端执行。需要 Python 3.8 或更高版本，仅使用标准库。

```powershell
python scripts/check_project.py
```

脚本检查地点及朝代字段、史料链接格式、奇遇分支、Xcode 源码与资源清单。编译及触屏体验按 [iOS 验收步骤](ios/README.md#第一站验收) 在 Mac 和 iPhone 上确认。
