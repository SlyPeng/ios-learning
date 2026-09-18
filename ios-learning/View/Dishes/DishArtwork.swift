import SwiftUI
import ImageIO

enum DishImages {
    private static let tiles: [UIImage] = {
        guard let atlas = UIImage(named: "DishAtlas")?.cgImage else { return [] }
        let side = CGFloat(atlas.width) / 3
        return (0..<9).compactMap { index in
            // The atlas keeps slightly more tabletop below the last row of plates.
            let rect = CGRect(x: CGFloat(index % 3) * side, y: CGFloat(index / 3) * CGFloat(atlas.height) * 0.315, width: side, height: side)
            return atlas.cropping(to: rect).map { UIImage(cgImage: $0) }
        }
    }()

    static func image(artwork: Int, photo: Data? = nil) -> UIImage {
        if let photo, let image = UIImage(data: photo) { return image }
        if !tiles.isEmpty { return tiles[min(max(artwork, 0), tiles.count - 1)] }
        return UIImage(systemName: "fork.knife.circle.fill") ?? UIImage()
    }

    static func preparedPhoto(_ data: Data) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 1600
              ] as CFDictionary) else { return nil }
        return UIImage(cgImage: image).jpegData(compressionQuality: 0.85)
    }
}

struct DishArtwork: View {
    let artwork: Int
    var photo: Data? = nil

    var body: some View {
        Image(uiImage: DishImages.image(artwork: artwork, photo: photo))
            .resizable()
            .aspectRatio(contentMode: .fill)
    }
}

struct DishFramePreference: PreferenceKey {
    static var defaultValue: [String: CGRect] = [:]
    static func reduce(value: inout [String: CGRect], nextValue: () -> [String: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

extension View {
    func dishFrame(_ key: String) -> some View {
        background {
            GeometryReader { geometry in
                Color.clear.preference(key: DishFramePreference.self, value: [key: geometry.frame(in: .global)])
            }
        }
    }
}
