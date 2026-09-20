//
//  PlazaItem.swift
//  ios-learning
//
//  广场里的一个格子。
//

import SwiftUI

/// 广场的内容格子。
///
/// 目前只有一个内置格子：地图。后续练习动画与布局时，往 `Kind` 里加新的类型即可。
struct PlazaItem: Identifiable, Hashable {
    enum Kind: String, Hashable, CaseIterable {
        case map
    }

    var kind: Kind
    /// 格子宽高比（宽 ÷ 高），瀑布流据此决定高度。
    var aspectRatio: CGFloat = PlazaItem.mapAspectRatio

    var id: Kind { kind }

    /// 和地图详情区保持一致，快照不需要裁切。
    static let mapAspectRatio: CGFloat = 0.9
    /// 地图快照的渲染尺寸：列表和卡片共用，缓存命中后点开不会闪。
    static let mapSnapshotSize = CGSize(width: 360, height: 400)

    /// 广场内置的内容：一个地图格子。
    static let builtIn: [PlazaItem] = [PlazaItem(kind: .map)]
}
