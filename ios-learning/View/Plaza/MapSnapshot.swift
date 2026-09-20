//
//  MapSnapshot.swift
//  ios-learning
//
//  把地图渲染成静态图片，供共享元素动画使用。
//

import MapKit
import SwiftUI

/// 地图快照缓存。
///
/// 动画里每帧都让 MapKit 按新尺寸重新排版会掉帧，所以形变过程用一张静态快照，
/// 到位之后再交叉淡入真正的 `CustomMapView`。
@MainActor
final class MapSnapshotLoader {
    static let shared = MapSnapshotLoader()

    private var cache: [String: UIImage] = [:]

    func image(region: MKCoordinateRegion, size: CGSize, scale: CGFloat, style: UIUserInterfaceStyle) async -> UIImage? {
        let key = "\(region.center.latitude),\(region.center.longitude),\(Int(size.width))x\(Int(size.height))@\(scale)|\(style.rawValue)"
        if let cached = cache[key] { return cached }

        let options = MKMapSnapshotter.Options()
        options.region = region
        options.size = size
        options.showsBuildings = true
        options.traitCollection = UITraitCollection(traitsFrom: [
            UITraitCollection(userInterfaceStyle: style),
            UITraitCollection(displayScale: scale)
        ])

        let snapshotter = MKMapSnapshotter(options: options)
        guard let snapshot = try? await snapshotter.start() else { return nil }
        cache[key] = snapshot.image
        return snapshot.image
    }
}

/// 静态地图预览。列表格子和动画卡片用同一个尺寸，缓存可以共用，点开时不会闪。
struct MapSnapshotImage: View {
    var region: MKCoordinateRegion
    var size: CGSize

    @Environment(\.displayScale) private var displayScale
    @Environment(\.colorScheme) private var colorScheme
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            Rectangle().fill(Color(.secondarySystemFill))
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            }
        }
        .clipped()
        .task(id: "\(size.width)x\(size.height)-\(colorScheme)") {
            image = await MapSnapshotLoader.shared.image(
                region: region,
                size: size,
                scale: displayScale,
                style: colorScheme == .dark ? .dark : .light
            )
        }
    }
}
