# 苏州漫游 · iPhone

[项目首页](../README.md) · [开发计划](../docs/开发计划.md) · [内容与奇遇](../docs/内容与奇遇.md)

打开即为地图。左上切换年代，右上切画风，底部进入路线编辑。时代开关更新已收录地点的标注和故事，自己的途经点按原顺序保留。水墨与科幻使用街区矢量细节和绘制效果，写实使用 MapKit 混合影像。南宋与明代的对照滑块用于在同一屏幕阅读古图原幅和现今地图；目前古图采用原有方位与比例。

## 在 Windows 用 VS Code

在 VS Code 选择「文件 → 打开文件夹」并打开本 README 所在的 `ios` 目录。史料放在 `SuzhouWalk/places.json` 的 `stories` 中，每条包含时期、地图标注、问题、叙述和出处。修改界面可编辑同目录下的 Swift 文件。在此目录运行 `python -m json.tool SuzhouWalk/places.json` 可检查 JSON 语法。

这个 SwiftUI 工程使用 Apple 的 iOS SDK。Windows 适合编辑源文件，在配有 Xcode 的 Mac 上完成编译、模拟器和真机验证。[Swift 的 VS Code 说明](https://www.swift.org/documentation/articles/getting-started-with-vscode-swift.html) · [Xcode 系统要求](https://developer.apple.com/support/xcode/)

## 运行

在 Mac 上用 Xcode 15 或更高版本打开同目录的 `SuzhouWalk.xcodeproj`。选择 `SuzhouWalk` 和一个 iOS 17 或更高版本的 iPhone 模拟器，按 ⌘R。项目使用 SwiftUI、MapKit 和随包 JSON，无第三方依赖或地图 Key。地图底图和出处链接需要网络，内置史料与行程可离线打开。

在自己的 iPhone 上试用时，在 Xcode 的 Settings → Accounts 登录 Apple 账户，连接手机，在项目的 Signing & Capabilities 中选择自己的 Team 和唯一的 Bundle Identifier，再选择设备运行。按设备提示完成开发者模式与信任设置。[Apple 真机运行说明](https://developer.apple.com/documentation/xcode/running-your-app-on-simulated-or-physical-devices)

在 Mac 上也可以从仓库根目录先做一次模拟器编译。下面的命令把产物放进临时目录，适合用来记录首次构建结果。

```sh
xcodebuild -project ios/SuzhouWalk.xcodeproj -target SuzhouWalk \
  -configuration Debug -sdk iphonesimulator CODE_SIGNING_ALLOWED=NO \
  SYMROOT="${TMPDIR}/SuzhouWalkBuild" OBJROOT="${TMPDIR}/SuzhouWalkIntermediates" build
```

## 第一站验收

1. 在同一视野内切换水墨、科幻、写实。移动和缩放地图；在左上选择南宋，找到韩园。打开「古今对照」拖动滑块，再点古图侧查看原幅与出处。
2. 点「我的位置」。在授权时确认地图转到当前位置；在拒绝授权时确认仍可选点。在苏州以外可点「古城全图」继续查看样例。
3. 新建路线，按顺序点选文庙、任意路口、沧浪亭。打开「编辑路线」→「编辑」，调整顺序和删除一站。路线的实线为 MapKit 返回的步行路段，虚线为待查询或查询失败路段。查看各站内容和已取得的步行路段旁 100 米内的已收录地点。
4. 给地点评分和写笔记，结束进程再打开，核对顺序、分数和文字。切换到另一条路线验证两条路线可独立编辑。地点和路线都可从系统分享面板预览并取消发送。
5. 选择「历代」，点沧浪亭再点「查看作品、人物与事件」，对读苏舜钦与归有光。切换到明代后，之前保留的文庙途经点应仍在路线中，详情显示该时期的收录状态。
6. 清代菜单提供馆藏入口。南宋和明代可从年代菜单打开古图阅读页，用缩放滑块细读图版。
7. 在未到访的沧浪亭选北宋并点「我来过」，应进入「水边择亭」。先返回，再用「进入奇遇」重开；任选一笔后结束 App，重开并进入同一个地点，应能重读所选结果。
8. 在另一个全新模拟器上选择另一笔，核对文字与首次不同。选明代时不显示北宋剧情，切回北宋可重读已完成的手记。

9. 路线栏默认收起。点底部地图图标可选择古城全图、山塘至虎丘或全部收录区域。放大水墨或科幻地图查看桥面、虚线步道和街名，画风菜单可关闭街名标注。点路线图标直接编辑或复制山塘六站行程。

10. 点左上的地点数，选狮子林。分别读元、明、清三期，再回到古城全图。从「编辑路线」创建城西主题路线，确认依次出现阊门、留园，旧行程仍可选。

## 内容来源

### 街区底图

古城主题底图取自 OpenStreetMap，提取窗口为东经 120.565–120.643°、北纬 31.282–31.352°，约 7.4 × 7.8 公里。共 16,508 个道路、河道、绿地和建筑要素。全图优先绘制主路和水系，放大后按视野载入街巷与建筑。适配数据保存于 `GusuStreets.dataset/streets.json`，每行为要素类别、地名和经纬度顶点。该地理数据按 Open Database License 1.0 提供，地图界面附有署名。原生底图与步行路径由 MapKit 提供。Windows 独立预览使用同一批矢量要素，虚线仅表示途经顺序。[OpenStreetMap 数据及许可](https://www.openstreetmap.org/copyright)

地点数据位于 `SuzhouWalk/places.json`。苏州市地方志办的文章收录了两篇作品的节选，苏州市园林局的园史记载了清代移亭。沧浪亭坐标取自世界遗产定期报告，标注园林整体位置，入口与步行路径有待实走核对。[作品与沿革](https://dfzb.suzhou.gov.cn/dfzb/szdq/202310/9ddbff4b870f49368217365a9480ab63.shtml) · [园史](https://ylj.suzhou.gov.cn/szsylj/sjyc/201904/92cba6ca05a2451bb363c82895cc862e.shtml) · [遗产地坐标](https://whc.unesco.org/document/217309)

本次新增 12 处标记采用 OSM 的同名地点或建筑轮廓中心，标记用于读史，实际入园位置须核对现场指引。每处的 OSM 对象链接在地点 JSON 的 coordinateSource，人物、作品及断代出处在各条故事内。

苏州文庙的标记为院落概略位置。北宋州学、南宋重修与清同治年间重建据苏州市地方志办。[文庙沿革](https://dfzb.suzhou.gov.cn/dfzb/szdq/201901/57c24d8ceee54595850596099a7a5c26.shtml) · [文庙坐标](https://en.wikipedia.org/wiki/Suzhou_Confucian_Temple)

南宋《平江图》照片由 kanegen 拍摄，依据 CC BY 2.0 收录，随包保存原图。[图版](https://commons.wikimedia.org/wiki/File:Pingjiangtu.jpg) · [授权说明](https://creativecommons.org/licenses/by/2.0/)

明正德元年《姑苏志》苏州府城图，王鏊、林世远，图源标注为公有领域。清代《苏州府舆图》提供馆藏页面入口。[明代图版](https://commons.wikimedia.org/wiki/File:City_wall_of_Suzhou_in_1506.jpg) · [清代图录](https://digitalatlas.asdc.sinica.edu.tw/map_detail.jsp?id=A104000067)
