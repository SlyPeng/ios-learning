import SwiftUI
import UIKit

struct MomentumDemo: View {
    @Environment(\.designReduceMotion) private var reduceMotion
    @State private var corner = "左上"

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            MomentumSurface(reduceMotion: reduceMotion) { corner = $0 }
                .frame(height: 300)
                .clipShape(.rect(cornerRadius: 24))
                .accessibilityIdentifier("momentum.surface")
            Label("吸附位置：\(corner)", systemImage: "scope")
                .font(.subheadline.weight(.medium))
            DemoNote(title: "轻甩，或者中途抓住", text: "拖动蓝色方块，松手后会根据方向与速度吸附到四角。试着拖过边界感受阻力，或在回弹中重新抓住它。VoiceOver 可通过自定操作选择四角。")
        }
    }
}

enum PlaygroundMotion {
    static func projected(_ position: CGFloat, velocity: CGFloat) -> CGFloat {
        position + (velocity / 1000) * 0.998 / (1 - 0.998)
    }

    static func resisted(_ value: CGFloat, lower: CGFloat, upper: CGFloat, dimension: CGFloat) -> CGFloat {
        let edge = min(max(value, lower), upper)
        let overshoot = value - edge
        return edge + overshoot * dimension * 0.55 / (dimension + 0.55 * abs(overshoot))
    }
}

private struct MomentumSurface: UIViewRepresentable {
    let reduceMotion: Bool
    let onSnap: (String) -> Void

    func makeUIView(context: Context) -> MomentumSurfaceView {
        let view = MomentumSurfaceView()
        view.reduceMotion = reduceMotion
        view.onSnap = onSnap
        return view
    }

    func updateUIView(_ uiView: MomentumSurfaceView, context: Context) {
        uiView.reduceMotion = reduceMotion
        uiView.onSnap = onSnap
    }

    static func dismantleUIView(_ uiView: MomentumSurfaceView, coordinator: ()) {
        uiView.stopMotion()
    }
}

private final class MomentumTile: UIView {
    var touchFinished: (() -> Void)?

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesEnded(touches, with: event)
        touchFinished?()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesCancelled(touches, with: event)
        touchFinished?()
    }
}

final class MomentumSurfaceView: UIView {
    var reduceMotion = false
    var onSnap: ((String) -> Void)?
    private let tile = MomentumTile()
    private let icon = UIImageView(image: UIImage(systemName: "hand.draw.fill"))
    private let markers = (0..<4).map { _ in UIView() }
    private let names = ["左上", "右上", "左下", "右下"]
    private var animator: UIViewPropertyAnimator?
    private var dragOrigin = CGPoint.zero
    private var selectedCorner = 0
    private var previousSize = CGSize.zero
    private lazy var pan = UIPanGestureRecognizer(target: self, action: #selector(drag(_:)))

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .secondarySystemGroupedBackground
        for marker in markers {
            marker.backgroundColor = .tertiarySystemFill
            marker.layer.cornerRadius = 24
            addSubview(marker)
        }
        tile.backgroundColor = .systemIndigo
        tile.layer.cornerRadius = 24
        tile.layer.shadowColor = UIColor.black.cgColor
        tile.layer.shadowOpacity = 0.12
        tile.layer.shadowRadius = 10
        tile.layer.shadowOffset = CGSize(width: 0, height: 5)
        tile.isAccessibilityElement = true
        tile.accessibilityLabel = "可拖动方块"
        tile.accessibilityHint = "使用自定操作移动到四角"
        tile.accessibilityValue = names[0]
        tile.accessibilityIdentifier = "momentum.tile"
        icon.tintColor = .white
        icon.contentMode = .scaleAspectFit
        tile.addSubview(icon)
        addSubview(tile)
        tile.addGestureRecognizer(pan)
        tile.touchFinished = { [weak self] in
            guard let self, self.pan.state != .began, self.pan.state != .changed else { return }
            self.settle(at: self.selectedCorner, velocity: .zero)
        }
        tile.accessibilityCustomActions = names.enumerated().map { index, name in
            UIAccessibilityCustomAction(name: "移至\(name)") { [weak self] _ in
                self?.settle(at: index, velocity: .zero)
                return true
            }
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private var snapPoints: [CGPoint] {
        let farX = max(bounds.width - 56, 56)
        let farY = max(bounds.height - 56, 56)
        return [CGPoint(x: 56, y: 56), CGPoint(x: farX, y: 56), CGPoint(x: 56, y: farY), CGPoint(x: farX, y: farY)]
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard previousSize != bounds.size else { return }
        previousSize = bounds.size
        stopMotion()
        for (marker, point) in zip(markers, snapPoints) {
            marker.bounds = CGRect(x: 0, y: 0, width: 80, height: 80)
            marker.center = point
        }
        tile.bounds = CGRect(x: 0, y: 0, width: 80, height: 80)
        tile.center = snapPoints[selectedCorner]
        icon.frame = tile.bounds.insetBy(dx: 22, dy: 22)
    }

    func stopMotion() {
        // Capture the presentation frame before stopping; the model already holds the target.
        let visibleFrame = tile.layer.presentation()?.frame
        animator?.stopAnimation(true)
        animator = nil
        if let visibleFrame { tile.frame = visibleFrame }
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        // UIKit normally hit-tests the model frame, which is already at the landing corner.
        if animator?.state == .active, let frame = tile.layer.presentation()?.frame {
            guard isUserInteractionEnabled, !isHidden, alpha > 0.01, bounds.contains(point) else { return nil }
            if frame.contains(point) {
                stopMotion()
                return tile
            }
            // Do not expose the invisible model-frame target as another draggable tile.
            return self
        }
        return super.hitTest(point, with: event)
    }

    @objc private func drag(_ gesture: UIPanGestureRecognizer) {
        switch gesture.state {
        case .began:
            stopMotion()
            dragOrigin = tile.center
            track(gesture.translation(in: self))
        case .changed:
            track(gesture.translation(in: self))
        case .ended:
            let velocity = gesture.velocity(in: self)
            let projected = CGPoint(
                x: PlaygroundMotion.projected(tile.center.x, velocity: velocity.x),
                y: PlaygroundMotion.projected(tile.center.y, velocity: velocity.y)
            )
            let index = snapPoints.indices.min {
                hypot(snapPoints[$0].x - projected.x, snapPoints[$0].y - projected.y)
                    < hypot(snapPoints[$1].x - projected.x, snapPoints[$1].y - projected.y)
            } ?? selectedCorner
            settle(at: index, velocity: velocity)
        case .cancelled, .failed:
            settle(at: selectedCorner, velocity: .zero)
        default:
            break
        }
    }

    private func track(_ translation: CGPoint) {
        tile.center = CGPoint(
            x: PlaygroundMotion.resisted(dragOrigin.x + translation.x, lower: 56, upper: max(bounds.width - 56, 56), dimension: max(bounds.width, 1)),
            y: PlaygroundMotion.resisted(dragOrigin.y + translation.y, lower: 56, upper: max(bounds.height - 56, 56), dimension: max(bounds.height, 1))
        )
    }

    private func settle(at index: Int, velocity: CGPoint) {
        stopMotion()
        selectedCorner = index
        let target = snapPoints[index]
        tile.accessibilityValue = names[index]

        if reduceMotion {
            tile.center = target
            onSnap?(names[index])
            return
        }

        let delta = CGPoint(x: target.x - tile.center.x, y: target.y - tile.center.y)
        // UIKit expects velocity relative to the remaining distance, independently per axis.
        let relative = CGVector(
            dx: abs(delta.x) > 1 ? velocity.x / delta.x : 0,
            dy: abs(delta.y) > 1 ? velocity.y / delta.y : 0
        )
        let timing = UISpringTimingParameters(dampingRatio: 0.8, initialVelocity: relative)
        let motion = UIViewPropertyAnimator(duration: 0.4, timingParameters: timing)
        motion.addAnimations { [weak self] in self?.tile.center = target }
        motion.addCompletion { [weak self] position in
            guard let self, position == .end else { return }
            self.onSnap?(self.names[index])
            UISelectionFeedbackGenerator().selectionChanged()
        }
        animator = motion
        motion.startAnimation()
    }
}
