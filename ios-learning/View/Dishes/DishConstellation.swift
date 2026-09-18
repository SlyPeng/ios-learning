import SwiftUI
import UIKit

enum DishHexLayout {
    static func point(at index: Int, spacing: CGFloat = 114) -> CGPoint {
        guard index > 0 else { return .zero }
        var remaining = index - 1
        var ring = 1
        while remaining >= 6 * ring {
            remaining -= 6 * ring
            ring += 1
        }
        let directions = [(1, 0), (0, 1), (-1, 1), (-1, 0), (0, -1), (1, -1)]
        var q = 0
        var r = -ring
        for direction in directions {
            let steps = min(remaining, ring)
            q += direction.0 * steps
            r += direction.1 * steps
            remaining -= steps
            if steps < ring { break }
        }
        return CGPoint(x: spacing * (CGFloat(q) + CGFloat(r) / 2), y: spacing * sqrt(3) / 2 * CGFloat(r))
    }
}

@MainActor
final class DishCanvasControl {
    weak var view: DishConstellationView?


    func prepareArrival(_ dish: Dish, dishes: [Dish]) -> CGRect? {
        view?.arrivalFocusID = dish.id
        view?.update(dishes: dishes, hidden: dish.id)
        view?.focus(dish.id, animated: false)
        return view?.dishFrame(dish.id)
    }
}

struct DishConstellation: UIViewRepresentable {
    let dishes: [Dish]
    let hidden: UUID?
    let control: DishCanvasControl
    let reduceMotion: Bool

    func makeUIView(context: Context) -> DishConstellationView {
        let view = DishConstellationView()
        control.view = view
        view.reduceMotion = reduceMotion
        view.update(dishes: dishes, hidden: hidden)
        return view
    }

    func updateUIView(_ view: DishConstellationView, context: Context) {
        control.view = view
        view.reduceMotion = reduceMotion
        view.update(dishes: dishes, hidden: hidden)
    }
}

final class DishConstellationView: UIScrollView, UIScrollViewDelegate {
    var reduceMotion = false
    var arrivalFocusID: UUID?
    let detailStage = DishDetailStage()
    private let field = UIView()
    private var dishes: [Dish] = []
    private var buttons: [UUID: DishPlateButton] = [:]
    private var lastSize = CGSize.zero
    private var fieldSide: CGFloat = 1000
    private var arrangedIDs: [UUID] = []
    private var hiddenID: UUID?
    private var centers: [UUID: CGPoint] = [:]
    private var centerBounds = CGRect.zero
    private var detailViewport: (offset: CGPoint, zoom: CGFloat)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        delegate = self
        detailStage.onInteractionChange = { [weak self] active in
            self?.setDetailActive(active)
        }
        minimumZoomScale = 0.55
        maximumZoomScale = 2
        bounces = true
        bouncesZoom = false
        alwaysBounceHorizontal = true
        alwaysBounceVertical = true
        showsHorizontalScrollIndicator = false
        showsVerticalScrollIndicator = false
        delaysContentTouches = false
        canCancelContentTouches = true
        contentInsetAdjustmentBehavior = .never
        topEdgeEffect.isHidden = true
        bottomEdgeEffect.isHidden = true
        leftEdgeEffect.isHidden = true
        rightEdgeEffect.isHidden = true
        backgroundColor = .clear
        field.frame = CGRect(x: 0, y: 0, width: fieldSide, height: fieldSide)
        addSubview(field)
        contentSize = field.bounds.size
        accessibilityIdentifier = "dishes.canvas"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil { detailStage.removeAll() }
    }

    override func touchesShouldCancel(in view: UIView) -> Bool { true }

    private func setDetailActive(_ active: Bool) {
        if active {
            guard detailViewport == nil else { return }
            let offset = contentOffset
            detailViewport = (offset, zoomScale)
            isScrollEnabled = false
            setContentOffset(offset, animated: false)
        } else if let viewport = detailViewport {
            detailViewport = nil
            setZoomScale(viewport.zoom, animated: false)
            setContentOffset(viewport.offset, animated: false)
            isScrollEnabled = true
        }
    }

    func celebrateArrival(_ id: UUID) {
        guard let button = buttons[id] else { return }
        hiddenID = nil
        button.isHidden = false
        DishServingFeedback.animate(on: button, photo: button.photo, reduceMotion: reduceMotion)
    }

    func update(dishes: [Dish], hidden: UUID?) {
        self.dishes = dishes
        hiddenID = hidden
        let ids = dishes.map(\.id)
        let radius = dishes.map { hypot(DishHexLayout.point(at: $0.position).x, DishHexLayout.point(at: $0.position).y) }.max() ?? 0
        // Leave enough table around the outer ring to center a dish at any zoom.
        let margin = max(2000, max(bounds.width, bounds.height) * 2 / minimumZoomScale)
        let newSide = radius * 2 + margin
        if ids != arrangedIDs || abs(newSide - fieldSide) > 1 {
            let oldCenter = CGPoint(x: fieldSide / 2, y: fieldSide / 2)
            let priorScale = zoomScale
            let priorOffset = contentOffset
            setZoomScale(1, animated: false)
            fieldSide = newSide
            field.bounds = CGRect(x: 0, y: 0, width: newSide, height: newSide)
            field.frame = field.bounds
            contentSize = field.bounds.size
            for id in buttons.keys.filter({ !ids.contains($0) }) {
                buttons.removeValue(forKey: id)?.removeFromSuperview()
                centers.removeValue(forKey: id)
            }
            for dish in dishes {
                let button = buttons[dish.id] ?? makeButton(dish)
                let point = DishHexLayout.point(at: dish.position)
                centers[dish.id] = CGPoint(x: newSide / 2 + point.x, y: newSide / 2 + point.y)
                button.transform = .identity
                button.frame = CGRect(x: newSide / 2 + point.x - 56, y: newSide / 2 + point.y - 56, width: 112, height: 112)
            }
            setZoomScale(priorScale, animated: false)
            contentOffset = CGPoint(x: priorOffset.x + (newSide / 2 - oldCenter.x) * priorScale, y: priorOffset.y + (newSide / 2 - oldCenter.y) * priorScale)
            arrangedIDs = ids
            let points = Array(centers.values)
            let minX = points.map(\.x).min() ?? newSide / 2
            let minY = points.map(\.y).min() ?? newSide / 2
            centerBounds = CGRect(x: minX, y: minY, width: (points.map(\.x).max() ?? minX) - minX, height: (points.map(\.y).max() ?? minY) - minY)
        }
        for (id, button) in buttons {
            button.isHidden = id == hidden
        }
        updateScrollLimits()
        updateLens()
        if let arrivalFocusID { focus(arrivalFocusID, animated: false) }
    }

    private func makeButton(_ dish: Dish) -> DishPlateButton {
        let button = DishPlateButton()
        button.photo.image = DishImages.image(artwork: dish.artwork, photo: dish.photo)
        button.accessibilityLabel = dish.name
        button.accessibilityHint = "查看口味、材料和制作步骤"
        button.accessibilityIdentifier = "dish.\(dish.name)"
        button.addAction(UIAction { [weak self, weak button] _ in
            guard let self, let button else { return }
            self.setContentOffset(self.contentOffset, animated: false)
            self.detailStage.open(dish, from: button.photo, reduceMotion: self.reduceMotion)
        }, for: .touchUpInside)
        field.addSubview(button)
        buttons[dish.id] = button
        return button
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if bounds.size != lastSize, bounds.width > 0, bounds.height > 0 {
            let previousSize = lastSize
            lastSize = bounds.size
            update(dishes: dishes, hidden: hiddenID)
            if previousSize == .zero {
                focus(nil, animated: false)
            } else {
                contentOffset = CGPoint(x: contentOffset.x + (previousSize.width - bounds.width) / 2,
                                        y: contentOffset.y + (previousSize.height - bounds.height) / 2)
            }
        }
        updateLens()
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? { field }
    func scrollViewDidScroll(_ scrollView: UIScrollView) { updateLens() }
    func scrollViewDidZoom(_ scrollView: UIScrollView) {
        updateScrollLimits()
        if isZooming { constrainZoomOffset() }
        updateLens()
    }

    private func constrainZoomOffset() {
        let offset = CGPoint(
            x: min(max(contentOffset.x, -contentInset.left), contentSize.width - bounds.width + contentInset.right),
            y: min(max(contentOffset.y, -contentInset.top), contentSize.height - bounds.height + contentInset.bottom)
        )
        if offset != contentOffset { setContentOffset(offset, animated: false) }
    }

    func zoom(by factor: CGFloat) {
        let point = convert(CGPoint(x: bounds.midX, y: bounds.midY), to: field)
        setZoomScale(min(max(zoomScale * factor, minimumZoomScale), maximumZoomScale), animated: false)
        center(on: point, animated: false)
    }

    func focus(_ id: UUID?, animated: Bool) {
        let point = id.flatMap { centers[$0] } ?? CGPoint(x: fieldSide / 2, y: fieldSide / 2)
        setZoomScale(1.15, animated: false)
        center(on: point, animated: animated && !reduceMotion)
    }

    private func center(on point: CGPoint, animated: Bool) {
        updateScrollLimits()
        let x = point.x * zoomScale - bounds.width / 2
        let y = point.y * zoomScale - bounds.height / 2
        setContentOffset(CGPoint(x: min(max(x, -contentInset.left), contentSize.width - bounds.width + contentInset.right),
                                 y: min(max(y, -contentInset.top), contentSize.height - bounds.height + contentInset.bottom)), animated: animated)
        updateLens()
    }

    func dishFrame(_ id: UUID) -> CGRect? {
        guard let button = buttons[id] else { return nil }
        return button.convert(button.bounds, to: nil)
    }

    private func updateScrollLimits() {
        guard !centers.isEmpty, bounds.width > 0, bounds.height > 0 else { return }
        let next = UIEdgeInsets(top: bounds.height / 2 - centerBounds.minY * zoomScale,
                                left: bounds.width / 2 - centerBounds.minX * zoomScale,
                                bottom: bounds.height / 2 - (fieldSide - centerBounds.maxY) * zoomScale,
                                right: bounds.width / 2 - (fieldSide - centerBounds.maxX) * zoomScale)
        if contentInset != next {
            // Updating zoom-dependent limits must not translate the pinch's current viewport.
            let offset = contentOffset
            contentInset = next
            setContentOffset(offset, animated: false)
        }
    }

    private func updateLens() {
        guard bounds.width > 0, bounds.height > 0 else { return }
        let radius = min(bounds.width, bounds.height) * 0.6
        for (id, button) in buttons {
            guard let logical = centers[id] else { continue }
            let center = field.convert(logical, to: self)
            let vector = CGPoint(x: center.x - bounds.midX, y: center.y - bounds.midY)
            let lens = DishLens.values(distance: hypot(vector.x, vector.y), radius: radius, reducedMotion: reduceMotion)
            button.center = CGPoint(x: logical.x + vector.x * (lens.position - 1) / zoomScale,
                                    y: logical.y + vector.y * (lens.position - 1) / zoomScale)
            button.transform = CGAffineTransform(scaleX: lens.scale, y: lens.scale)
        }
        detailStage.synchronizeClosingCards()
    }

}

private final class DishPlateButton: UIButton {
    let photo = UIImageView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        photo.contentMode = .scaleAspectFill
        photo.clipsToBounds = true
        photo.isUserInteractionEnabled = false
        addSubview(photo)
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.14
        layer.shadowRadius = 12
        layer.shadowOffset = CGSize(width: 0, height: 5)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        photo.frame = bounds
        photo.layer.cornerRadius = bounds.width / 2
    }

    override var isHighlighted: Bool {
        didSet { photo.alpha = isHighlighted ? 0.72 : 1 }
    }
}

/// Integrating the scale curve compresses spacing along with the icons, keeping the honeycomb packed.
enum DishLens {
    static func values(distance: CGFloat, radius: CGFloat, reducedMotion: Bool = false) -> (scale: CGFloat, position: CGFloat) {
        guard !reducedMotion else { return (1, 1) }
        let d = distance / max(radius, 1)
        let scale = 0.58 + 0.50 * exp(-d * d)
        let position = d < 0.001 ? 1.08 : 0.58 + 0.50 * sqrt(.pi) / (2 * d) * erf(d)
        return (scale, position)
    }
}
