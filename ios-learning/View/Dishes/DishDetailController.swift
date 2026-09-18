import SwiftUI
import UIKit

struct DishHeroImage: UIViewRepresentable {
    let image: UIImage

    func makeUIView(context: Context) -> UIImageView {
        let view = UIImageView(image: image)
        view.contentMode = .scaleAspectFill
        view.clipsToBounds = true
        view.accessibilityIdentifier = "dish.hero"
        view.isAccessibilityElement = false
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        return view
    }

    func updateUIView(_ view: UIImageView, context: Context) {
        if view.image !== image { view.image = image }
    }
}

struct DishGlassButton: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        if reduceTransparency || contrast == .increased {
            content.background(Color(.secondarySystemGroupedBackground), in: .circle)
                .overlay(Circle().stroke(.primary.opacity(0.2), lineWidth: 1))
        } else {
            content.glassEffect(.regular.interactive(), in: .circle)
        }
    }
}
