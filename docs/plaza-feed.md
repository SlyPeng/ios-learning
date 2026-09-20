# 广场：两列瀑布流 + 地图格子

入口：底部 **广场**。保持干净——没有导航标题，也没有说明文字，页面上只有格子本身。

## 体验

- 两列瀑布流，按「最短列优先」摆放，格子高度由宽高比决定，两列自然错落。
- 目前内置一个格子：地图。格子上是 Apple Park 附近的静态地图预览。
- 点击地图格子：预览从原位置展开成整页地图，封面、圆角、背景一起过渡，手感与 Call 页一致。
- 快到位时静态预览交叉淡入真正的 `Map`，之后可以正常拖动、缩放地图。
- 从卡片左侧边缘向右拖动可以返回，支持斜向拖动、轻甩和脱手回弹；打开或关闭途中可以再次抓住卡片。
- 减少动态效果：只做短淡入淡出，不产生大幅位移或缩放。

## 关键实现

`PlazaView.swift` 结构与 `Home.swift` 相同：格子、详情落点和临时动画层共用一组锚点，避免真实页面与动画图层切换时跳帧。详情页的静态布局只提供目标锚点，画面全部由 `PlazaCard` 按进度插值绘制。

`WaterfallLayout.swift` 用 SwiftUI 的 `Layout` 实现瀑布流。测量和摆放分开：`WaterfallColumnSolver` 是纯计算，负责按最短列分配 frame，因此可以脱离 SwiftUI 单独测试；`WaterfallLayout` 只负责用列宽测量子视图并调用 `place`。

`MapSnapshot.swift` 用 `MKMapSnapshotter` 把地图渲染成静态图片。动画期间每帧让 MapKit 按新尺寸重新排版会掉帧，所以形变过程交给快照；`PlazaCard` 里的真地图固定用**目标尺寸**排版，只做几何缩放，MapKit 不需要逐帧重排。快照尺寸写死在 `PlazaItem.mapSnapshotSize`，列表和卡片共用同一份缓存，点开时不会闪。

`CardTransition.swift` 是 Call 与广场共用的共享元素转场引擎（物理弹簧、拖动阻力、返回判定）。`CardGeometry` 提供两边共用的矩形插值与缩放。

## 后续扩展

- `PlazaItem.Kind` 目前只有 `map`，加新类型时在 `PlazaItemCover` 和 `PlazaView` 的详情区各加一个分支即可。
- 地图区域是 `MKCoordinateRegion.plaza`（Apple Park 近景），改这里就能换地点。
- `WaterfallLayout` 会一次性测量全部子视图（`Layout` 不是懒加载），内容变多后需要换成按列拆分的 `LazyVStack` 方案。

## 验证

`WaterfallLayoutTests` 检查最短列分配、等宽与间距、单列堆叠、空输入和非法宽度/列数。

`PlazaFeedUITests` 检查广场只显示地图格子且没有导航标题/说明文字，以及点击展开、向左关闭、从左侧边缘拖动返回的完整往返。

另外，DishTable 的两个捏合测试原本直接对全屏画布 `canvas.pinch`。画布会延伸到悬浮 tab bar 下面，捏合合成的手指会落到 tab bar 上；三个 tab 时那个位置正好是当前选中的「餐桌」，所以一直没暴露，加到四个 tab 后就会误切到「广场」。现已改为在盘子本身上捏合，触点留在画布中间。

使用已有模拟器运行测试；项目最低支持 iOS 26.1。快速重抓、触感和整体节奏仍建议在真机上体验。
