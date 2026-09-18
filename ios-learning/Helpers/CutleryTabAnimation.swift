import UIKit

/// Split the actual tab artwork so the moving utensils match its size, weight and tint.
@MainActor
final class CutleryTabAnimation: UIView {
    private weak var source: UIImageView?
    private var originalAlpha: CGFloat = 1

    static func play(on source: UIImageView) {
        guard let container = source.superview, let image = source.image,
              source.bounds.width > 0, source.bounds.height > 0 else { return }
        for overlay in container.subviews.compactMap({ $0 as? CutleryTabAnimation }) {
            overlay.finish()
        }
        let overlay = CutleryTabAnimation(frame: source.frame)
        overlay.isUserInteractionEnabled = false
        overlay.accessibilityElementsHidden = true
        overlay.source = source
        overlay.originalAlpha = source.alpha
        let bounds = overlay.bounds
        let artwork = UIGraphicsImageRenderer(size: bounds.size).image { _ in
            image.withTintColor(source.tintColor, renderingMode: .alwaysOriginal).draw(in: bounds)
        }
        let utensils = [CGFloat(0.25), CGFloat(0.75)].map { anchor in
            let utensil = UIImageView(image: artwork)
            utensil.bounds = bounds
            utensil.layer.anchorPoint = CGPoint(x: anchor, y: 0.9)
            utensil.layer.position = CGPoint(x: bounds.width * anchor, y: bounds.height * 0.9)
            let mask = CALayer()
            mask.backgroundColor = UIColor.black.cgColor
            mask.frame = CGRect(x: anchor < 0.5 ? 0 : bounds.midX, y: 0,
                                width: bounds.width / 2, height: bounds.height)
            utensil.layer.mask = mask
            overlay.addSubview(utensil)
            return utensil
        }
        container.addSubview(overlay)
        source.alpha = 0
        UIView.animateKeyframes(withDuration: 0.56, delay: 0, options: [.calculationModeCubic, .allowUserInteraction]) {
            UIView.addKeyframe(withRelativeStartTime: 0, relativeDuration: 0.42) {
                utensils[0].transform = CGAffineTransform(rotationAngle: .pi / 5)
                utensils[1].transform = CGAffineTransform(rotationAngle: -.pi / 5)
            }
            UIView.addKeyframe(withRelativeStartTime: 0.42, relativeDuration: 0.36) {
                utensils[0].transform = CGAffineTransform(rotationAngle: -.pi / 28)
                utensils[1].transform = CGAffineTransform(rotationAngle: .pi / 28)
            }
            UIView.addKeyframe(withRelativeStartTime: 0.78, relativeDuration: 0.22) {
                utensils.forEach { $0.transform = .identity }
            }
        } completion: { _ in overlay.finish() }
    }

    private func finish() {
        guard superview != nil else { return }
        source?.alpha = originalAlpha
        removeFromSuperview()
    }
}
