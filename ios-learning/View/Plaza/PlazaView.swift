//
//  PlazaView.swift
//  ios-learning
//
//  广场：类似小红书的两列瀑布流。
//

import SwiftUI

/// 广场 tab 的根视图。
///
/// 页面保持干净：没有导航标题，也没有额外的说明文字，只有格子本身。
/// 目前内置一个地图格子，点击后按 Call 页那套共享元素转场展开成地图界面，向右拖动返回。
struct PlazaView: View {
    var items: [PlazaItem] = PlazaItem.builtIn

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var selectedItem: PlazaItem?
    @State private var transition = CardTransition()

    var body: some View {
        ScrollView {
            WaterfallLayout(columns: 2, spacing: 12) {
                ForEach(items) { item in
                    Button {
                        selectedItem = item
                        transition.open(reduceMotion: reduceMotion)
                    } label: {
                        PlazaItemCell(item: item)
                            .opacity(selectedItem?.id == item.id ? 0 : 1)
                    }
                    .buttonStyle(CardPressStyle())
                    .transformAnchorPreference(key: AnchorKey.self, value: .bounds) { $0[item.anchorID + "_ROW"] = $1 }
                    .accessibilityLabel(item.accessibilityLabel)
                    .accessibilityIdentifier("plaza.item.\(item.kind.rawValue)")
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .scrollDisabled(transition.isVisible)
        .blur(radius: reduceTransparency ? 0 : 8 * backdropProgress)
        .allowsHitTesting(!transition.isVisible)
        .accessibilityHidden(transition.isVisible)
        .overlay {
            if let selectedItem {
                PlazaDetailTargets(item: selectedItem)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .overlayPreferenceValue(AnchorKey.self) { anchors in
            GeometryReader { geometry in
                if let item = selectedItem, transition.isVisible,
                   let row = anchors[item.anchorID + "_ROW"],
                   let cover = anchors[item.anchorID + "_COVER"],
                   let page = anchors["PLAZA_PAGE"],
                   let destinationMap = anchors["PLAZA_MAP"] {
                    Color.black.opacity(0.07 * backdropProgress)
                        .ignoresSafeArea()
                        .onTapGesture { transition.dismiss() }
                        .accessibilityHidden(true)
                    PlazaCard(
                        item: item,
                        transition: transition,
                        sourcePage: geometry[row],
                        sourceCover: geometry[cover],
                        destinationPage: geometry[page],
                        destinationMap: geometry[destinationMap],
                        safeArea: geometry.safeAreaInsets,
                        globalOrigin: geometry.frame(in: .global).origin
                    )
                    .opacity(transition.fade)
                }
            }
        }
        .onChange(of: transition.isVisible) { _, visible in
            if !visible { selectedItem = nil }
        }
        .onDisappear {
            transition.finishWhenHidden()
            selectedItem = nil
        }
    }

    private var backdropProgress: CGFloat {
        guard transition.isVisible else { return 0 }
        return min(max(transition.pose.progress, 0), 1) * max(0, 1 - (1 - transition.pose.scale) / 0.26) * transition.fade
    }
}

private extension PlazaItem {
    var anchorID: String { kind.rawValue }

    var accessibilityLabel: String {
        switch kind {
        case .map: "地图"
        }
    }
}

// MARK: - 格子

private struct PlazaItemCell: View {
    let item: PlazaItem

    var body: some View {
        PlazaItemCover(item: item)
            .aspectRatio(item.aspectRatio, contentMode: .fit)
            .clipShape(.rect(cornerRadius: 16))
            .anchorPreference(key: AnchorKey.self, value: .bounds) { [item.anchorID + "_COVER": $0] }
    }
}

/// 格子的封面。动画卡片也用同一个视图，来回才能对得上。
private struct PlazaItemCover: View {
    let item: PlazaItem

    var body: some View {
        switch item.kind {
        case .map:
            MapSnapshotImage(region: .plaza, size: PlazaItem.mapSnapshotSize)
        }
    }
}

// MARK: - 详情落点

/// 详情页的静态布局，只提供目标锚点；画面全部由 `PlazaCard` 按进度绘制。
private struct PlazaDetailTargets: View {
    let item: PlazaItem

    var body: some View {
        GeometryReader { geometry in
            let safe = geometry.safeAreaInsets
            let mapWidth = max(geometry.size.width - 32, 1)
            let mapHeight = mapWidth / max(item.aspectRatio, 0.1)
            VStack(spacing: 0) {
                Color.clear.frame(height: safe.top + 56)
                Color.clear
                    .frame(width: mapWidth, height: mapHeight)
                    .anchorPreference(key: AnchorKey.self, value: .bounds) { ["PLAZA_MAP": $0] }
                Spacer(minLength: 0)
            }
            .frame(width: geometry.size.width, height: geometry.size.height + safe.top + safe.bottom, alignment: .top)
            .transformAnchorPreference(key: AnchorKey.self, value: .bounds) { $0["PLAZA_PAGE"] = $1 }
            .offset(y: -safe.top)
            .opacity(0)
        }
    }
}

// MARK: - 共享元素卡片

private struct PlazaCard: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @GestureState private var gestureActive = false
    @State private var acceptsReturnGesture: Bool?
    let item: PlazaItem
    let transition: CardTransition
    let sourcePage: CGRect
    let sourceCover: CGRect
    let destinationPage: CGRect
    let destinationMap: CGRect
    let safeArea: EdgeInsets
    let globalOrigin: CGPoint

    private var progress: CGFloat { transition.pose.progress }
    private var basePage: CGRect { CardGeometry.interpolate(sourcePage, destinationPage, progress: progress) }
    private var page: CGRect { CardGeometry.transform(basePage, basePage: basePage, pose: transition.pose) }
    private var map: CGRect { CardGeometry.transform(CardGeometry.interpolate(sourceCover, destinationMap, progress: progress), basePage: basePage, pose: transition.pose) }
    private var chromeOpacity: CGFloat { min(max((progress - 0.55) / 0.45, 0), 1) }
    /// 快照负责整个形变过程，快到位时才交叉淡入真正的可交互地图。
    private var liveMapOpacity: CGFloat { min(max((progress - 0.75) / 0.25, 0), 1) }
    private var mapScale: CGFloat { destinationMap.width > 0 ? map.width / destinationMap.width : 1 }

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: cornerRadius)
                .fill(Color(.secondarySystemGroupedBackground))

            PlazaItemCover(item: item)
                .frame(width: map.width, height: map.height)
                .clipShape(.rect(cornerRadius: mapCornerRadius))
                .offset(x: map.minX - page.minX, y: map.minY - page.minY)
                .accessibilityHidden(true)

            // 用目标尺寸排版、只做几何缩放，MapKit 就不会每帧重新排版。
            CustomMapView(region: .plaza)
                .frame(width: destinationMap.width, height: destinationMap.height)
                .clipShape(.rect(cornerRadius: mapCornerRadius))
                .scaleEffect(mapScale, anchor: .topLeading)
                .offset(x: map.minX - page.minX, y: map.minY - page.minY)
                .opacity(liveMapOpacity)
                .allowsHitTesting(liveMapOpacity > 0.99)

            HStack {
                Button { transition.dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.body.weight(.semibold))
                        .frame(width: 44, height: 44)
                        .background(
                            reduceTransparency ? AnyShapeStyle(Color(.secondarySystemBackground)) : AnyShapeStyle(.regularMaterial),
                            in: .circle
                        )
                }
                .buttonStyle(CardPressStyle())
                .accessibilityLabel("关闭地图")
                .accessibilityIdentifier("plaza.close")
                Spacer()
            }
            .frame(width: max(destinationPage.width - 40, 1))
            .scaleEffect(transition.pose.scale, anchor: .topLeading)
            .offset(x: 20 * transition.pose.scale, y: (safeArea.top + 8) * transition.pose.scale)
            .opacity(chromeOpacity)

            Text("向右轻扫，返回")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(width: page.width)
                .offset(y: max(page.height - (safeArea.bottom + 48) * transition.pose.scale, 0))
                .opacity(chromeOpacity)
        }
        .frame(width: page.width, height: page.height, alignment: .topLeading)
        .clipShape(.rect(cornerRadius: cornerRadius))
        .shadow(color: .black.opacity(0.1 * chromeOpacity), radius: 20, y: 8)
        .contentShape(.rect)
        .simultaneousGesture(
            DragGesture(minimumDistance: 8, coordinateSpace: .global)
                .updating($gestureActive) { _, active, _ in active = true }
                .onChanged { value in
                    if acceptsReturnGesture == nil {
                        acceptsReturnGesture = CardGestureDecision.canBeginReturn(
                            startX: value.startLocation.x,
                            leftEdge: destinationPage.minX + globalOrigin.x,
                            translation: value.translation
                        )
                    }
                    guard acceptsReturnGesture == true else { return }
                    if !transition.isDragging {
                        transition.beginDrag(
                            at: value.startLocation,
                            page: page.offsetBy(dx: globalOrigin.x, dy: globalOrigin.y),
                            width: destinationPage.width
                        )
                    }
                    transition.drag(by: value.translation)
                }
                .onEnded { value in
                    if acceptsReturnGesture == true { transition.endDrag(velocity: value.velocity) }
                    acceptsReturnGesture = nil
                }
        )
        .onChange(of: gestureActive) { _, active in
            if !active {
                transition.cancelDrag()
                acceptsReturnGesture = nil
            }
        }
        .offset(x: page.minX, y: page.minY)
        .accessibilityAction(.escape) { transition.dismiss() }
    }

    private var cornerRadius: CGFloat { max(0, (12 + 16 * progress) * transition.pose.scale) }
    private var mapCornerRadius: CGFloat { max(0, (16 + 12 * progress) * transition.pose.scale) }
}

#Preview {
    PlazaView()
}
