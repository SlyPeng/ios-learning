import SwiftUI
import UIKit

/// A local stage keeps the table interactive while outgoing cards finish their own springs.
@MainActor
final class DishDetailStage {
    private(set) var cards: [UUID: DishDetailCard] = [:]
    private(set) var activeID: UUID?
    var onInteractionChange: ((Bool) -> Void)?
    private var parent: UIViewController?
    private let surface = DishDetailSurface()
    private var link: CADisplayLink?
    private var clock: DishDetailClock?
    private var lastTime: CFTimeInterval = 0

    func open(_ dish: Dish, from source: UIView, reduceMotion: Bool) {
        guard let window = source.window else { return }
        if parent == nil {
            let controller = UIViewController()
            controller.view = surface
            parent = controller
            surface.onResize = { [weak self] size in
                guard let self else { return }
                for card in self.cards.values {
                    card.resize(to: CGRect(origin: .zero, size: size), topInset: self.surface.window?.safeAreaInsets.top ?? 0)
                }
                self.startClock()
            }
            // The window overlay owns its controller hierarchy independently of SwiftUI's root.
            surface.frame = window.bounds
            surface.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            window.addSubview(surface)
        }
        guard let parent else { return }
        if let activeID, activeID != dish.id { close(activeID) }
        onInteractionChange?(true)
        let card: DishDetailCard
        if let existing = cards[dish.id] {
            card = existing
        } else {
            let sourceRect = source.convert(source.bounds, to: surface)
            card = DishDetailCard(dish: dish, source: source, sourceRect: sourceRect,
                                  destination: surface.bounds, topInset: window.safeAreaInsets.top,
                                  reduceMotion: reduceMotion)
            cards[dish.id] = card
            parent.addChild(card)
            surface.addSubview(card.view)
            card.didMove(toParent: parent)
            card.prepare()
            card.onClose = { [weak self] in self?.close(dish.id) }
            card.onDragEnd = { [weak self] dismiss in
                if dismiss { self?.close(dish.id) } else { self?.cards[dish.id]?.open() }
                self?.startClock()
            }
        }
        surface.superview?.bringSubviewToFront(surface)
        surface.bringSubviewToFront(card.view)
        activeID = dish.id
        card.open()
        startClock()
    }

    func close(_ id: UUID) {
        guard let card = cards[id] else { return }
        if activeID == id {
            activeID = nil
            onInteractionChange?(false)
        }
        card.close()
        startClock()
    }

    func synchronizeClosingCards() {
        for card in cards.values where card.closing { card.synchronizeSource() }
    }

    func removeAll() {
        link?.invalidate()
        link = nil
        clock = nil
        for card in cards.values { remove(card) }
        cards.removeAll()
        activeID = nil
        onInteractionChange?(false)
        surface.removeFromSuperview()
        parent?.view = nil
        parent = nil
    }

    private func remove(_ card: DishDetailCard) {
        card.source?.isHidden = false
        card.willMove(toParent: nil)
        card.view.removeFromSuperview()
        card.removeFromParent()
    }

    private func startClock() {
        guard link == nil else { return }
        let clock = DishDetailClock(stage: self)
        let link = CADisplayLink(target: clock, selector: #selector(DishDetailClock.tick(_:)))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        self.clock = clock
        self.link = link
        lastTime = 0
        link.add(to: .main, forMode: .common)
    }

    fileprivate func tick(_ display: CADisplayLink) {
        let elapsed = CGFloat(lastTime == 0 ? display.duration : min(display.timestamp - lastTime, 1.0 / 30))
        lastTime = display.timestamp
        var moving = false
        for (id, card) in cards {
            if card.dragging { continue }
            card.advance(elapsed)
            if card.motion.settled {
                if card.closing {
                    remove(card)
                    cards.removeValue(forKey: id)
                }
            } else { moving = true }
        }
        if !moving {
            link?.invalidate()
            link = nil
            clock = nil
        }
        if cards.isEmpty {
            surface.removeFromSuperview()
            parent?.view = nil
            parent = nil
        }
    }
}

/// Transparent space, and all closing cards, pass touches straight through to the table.
private final class DishDetailSurface: UIView {
    var onResize: ((CGSize) -> Void)?
    private var lastSize = CGSize.zero
    override func layoutSubviews() {
        super.layoutSubviews()
        if bounds.size != lastSize {
            lastSize = bounds.size
            onResize?(bounds.size)
        }
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let hit = super.hitTest(point, with: event)
        return hit === self ? nil : hit
    }
}

@MainActor
private final class DishDetailClock {
    weak var stage: DishDetailStage?
    init(stage: DishDetailStage) { self.stage = stage }
    @objc func tick(_ link: CADisplayLink) {
        guard let stage else { link.invalidate(); return }
        stage.tick(link)
    }
}

struct DishCardMotion {
    var values: [CallSpring]
    // Independent positional channels retain their own velocity when targets change.
    init(rect: CGRect, zoom: CGFloat, progress: CGFloat) {
        values = [rect.midX, rect.midY, rect.width, rect.height, zoom, progress].map { CallSpring(value: $0, target: $0) }
    }
    var rect: CGRect { CGRect(x: values[0].value - values[2].value / 2, y: values[1].value - values[3].value / 2,
                             width: max(1, values[2].value), height: max(1, values[3].value)) }
    var zoom: CGFloat { max(0.01, values[4].value) }
    var progress: CGFloat { values[5].value }
    var settled: Bool { values.enumerated().allSatisfy { $0.element.settled(tolerance: $0.offset < 4 ? 0.1 : 0.001) } }
    mutating func target(_ rect: CGRect, zoom: CGFloat, progress: CGFloat) {
        let targets = [rect.midX, rect.midY, rect.width, rect.height, zoom, progress]
        for index in values.indices { values[index].target = targets[index] }
    }
    mutating func advance(_ elapsed: CGFloat, closing: Bool) {
        var remaining = elapsed
        while remaining > 0 {
            let step = min(remaining, 1.0 / 120)
            for index in values.indices { values[index].advance(by: step, response: closing ? 0.30 : 0.36, damping: 0.90) }
            remaining -= step
        }
        if settled { for index in values.indices { values[index].value = values[index].target; values[index].velocity = 0 } }
    }
}

@MainActor
final class DishDetailCard: UIViewController, UIGestureRecognizerDelegate {
    let dish: Dish
    weak var source: UIView?
    private(set) var motion: DishCardMotion
    private(set) var closing = false
    private(set) var dragging = false
    var onClose: (() -> Void)?
    var onDragEnd: ((Bool) -> Void)?
    private let host: UIHostingController<DishDetail>
    private let appearance: DishDetailAppearance
    private let image: UIImage
    private var sourceRect: CGRect
    private var destination: CGRect
    private let reduceMotion: Bool
    private var hero = CGRect.zero
    private var dragStart = CGRect.zero
    private var dragZoom: CGFloat = 1
    private var grab = CGPoint.zero
    private weak var scroll: UIScrollView?

    init(dish: Dish, source: UIView, sourceRect: CGRect, destination: CGRect, topInset: CGFloat, reduceMotion: Bool) {
        self.dish = dish
        self.source = source
        self.sourceRect = sourceRect
        self.destination = destination
        self.reduceMotion = reduceMotion
        motion = DishCardMotion(rect: reduceMotion ? destination : sourceRect,
                                zoom: reduceMotion ? 1 : sourceRect.width / destination.width, progress: 0)
        let image = DishImages.image(artwork: dish.artwork, photo: dish.photo)
        self.image = image
        let appearance = DishDetailAppearance()
        self.appearance = appearance
        host = UIHostingController(rootView: DishDetail(dish: dish, onClose: {}, topInset: topInset, appearance: appearance, image: image))
        super.init(nibName: nil, bundle: nil)
        host.rootView = DishDetail(dish: dish, onClose: { [weak self] in self?.onClose?() }, topInset: topInset, appearance: appearance, image: image)
        host.safeAreaRegions = []
        loadViewIfNeeded()
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func loadView() {
        view = UIView(frame: destination)
        view.clipsToBounds = true
        view.autoresizesSubviews = false
        view.backgroundColor = .systemGroupedBackground
        addChild(host)
        host.view.autoresizingMask = []
        host.view.frame = CGRect(origin: .zero, size: destination.size)
        view.addSubview(host.view)
        host.didMove(toParent: self)
        host.view.layoutIfNeeded()
        scroll = host.view.firstDescendant(of: UIScrollView.self)
        refreshHero()
        if !reduceMotion {
            motion.values[4] = CallSpring(value: sourceRect.width / max(hero.width, 1), target: sourceRect.width / max(hero.width, 1))
        }
        let pan = UIPanGestureRecognizer(target: self, action: #selector(pan(_:)))
        pan.delegate = self
        view.addGestureRecognizer(pan)
        render()
    }

    func prepare() {
        host.view.layoutIfNeeded()
        scroll = host.view.firstDescendant(of: UIScrollView.self)
        refreshHero()
        if !reduceMotion {
            motion.values[4] = CallSpring(value: sourceRect.width / max(hero.width, 1), target: sourceRect.width / max(hero.width, 1))
        }
        render()
    }

    func resize(to rect: CGRect, topInset: CGFloat) {
        let resting = motion.settled && !closing && !dragging
        destination = rect
        host.rootView = DishDetail(dish: dish, onClose: { [weak self] in self?.onClose?() }, topInset: topInset, appearance: appearance, image: image)
        host.view.transform = .identity
        host.view.bounds = CGRect(origin: .zero, size: rect.size)
        host.view.setNeedsLayout()
        host.view.layoutIfNeeded()
        refreshHero()
        if resting { motion = DishCardMotion(rect: rect, zoom: 1, progress: 1) }
        if closing { updateClosingTarget() } else { motion.target(rect, zoom: 1, progress: 1) }
        render()
    }

    func open() {
        closing = false
        view.isUserInteractionEnabled = true
        view.accessibilityElementsHidden = false
        source?.isHidden = true
        motion.target(destination, zoom: 1, progress: 1)
    }

    func close() {
        closing = true
        dragging = false
        scroll?.isScrollEnabled = true
        // This changes hit testing immediately, without waiting for a spring or a controller completion.
        view.isUserInteractionEnabled = false
        view.accessibilityElementsHidden = true
        refreshHero()
        updateClosingTarget(followSource: false)
    }

    private func refreshHero() {
        if let image = host.view.descendant(identifier: "dish.hero") {
            hero = image.convert(image.bounds, to: host.view)
        } else { hero = CGRect(x: 0, y: 0, width: destination.width, height: destination.width) }
    }

    private func updateClosingTarget(followSource: Bool = true) {
        let previousTargets = motion.values.map(\.target)
        if let source, let surface = view.superview, source.window != nil {
            sourceRect = source.convert(source.bounds, to: surface)
        }
        motion.target(reduceMotion ? destination : sourceRect,
                      zoom: reduceMotion ? 1 : sourceRect.width / max(hero.width, 1), progress: 0)
        if followSource && !reduceMotion {
            // Carry the remaining return motion with the table instead of springing toward its movement.
            for index in 0..<5 {
                motion.values[index].value += motion.values[index].target - previousTargets[index]
            }
        }
    }

    func synchronizeSource() {
        updateClosingTarget()
        render()
    }

    func advance(_ elapsed: CGFloat) {
        if closing { updateClosingTarget() }
        motion.advance(elapsed, closing: closing)
        render()
    }

    private func render() {
        let rect = motion.rect
        let p = min(max(motion.progress, 0), 1)
        appearance.contentOpacity = reduceMotion ? 1 : DishDetailAppearance.opacity(at: p)
        view.bounds = CGRect(origin: .zero, size: rect.size)
        view.center = CGPoint(x: rect.midX, y: rect.midY)
        view.layer.cornerRadius = reduceMotion ? 0 : (1 - p) * rect.width / 2
        view.alpha = reduceMotion ? p : 1
        host.view.transform = CGAffineTransform(scaleX: motion.zoom, y: motion.zoom)
        let offset = reduceMotion ? CGPoint.zero : CGPoint(x: (hero.midX - destination.width / 2) * motion.zoom * (1 - p),
                                                          y: (hero.midY - destination.height / 2) * motion.zoom * (1 - p))
        host.view.center = CGPoint(x: rect.width / 2 - offset.x, y: rect.height / 2 - offset.y)
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return true }
        let velocity = pan.velocity(in: view)
        let atTop = scroll.map { $0.contentOffset.y <= -$0.adjustedContentInset.top + 1 } ?? true
        return velocity.x > abs(velocity.y) || (atTop && velocity.y > abs(velocity.x))
    }
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool { true }

    @objc private func pan(_ pan: UIPanGestureRecognizer) {
        guard let surface = view.superview else { return }
        let translation = pan.translation(in: surface)
        switch pan.state {
        case .began:
            dragging = true
            dragStart = motion.rect
            dragZoom = motion.zoom
            let location = pan.location(in: surface)
            grab = CGPoint(x: location.x - translation.x, y: location.y - translation.y)
            for index in motion.values.indices { motion.values[index].velocity = 0 }
            scroll?.isScrollEnabled = false
        case .changed:
            guard !reduceMotion else { return }
            let factor = max(0.76, 1 - hypot(translation.x, translation.y) / (destination.width * 2))
            let center = CGPoint(x: dragStart.midX + translation.x + (grab.x - dragStart.midX) * (1 - factor),
                                 y: dragStart.midY + translation.y + (grab.y - dragStart.midY) * (1 - factor))
            let values = [center.x, center.y, dragStart.width * factor, dragStart.height * factor, dragZoom * factor]
            for index in values.indices { motion.values[index].value = values[index] }
            render()
        case .ended, .cancelled, .failed:
            dragging = false
            scroll?.isScrollEnabled = true
            let velocity = pan.velocity(in: surface)
            if !reduceMotion {
                let distance = hypot(translation.x, translation.y)
                let factor = max(0.76, 1 - distance / (destination.width * 2))
                let factorVelocity = distance > 0 && factor > 0.76
                    ? -(translation.x * velocity.x + translation.y * velocity.y) / (distance * destination.width * 2) : 0
                motion.values[0].velocity = velocity.x - (grab.x - dragStart.midX) * factorVelocity
                motion.values[1].velocity = velocity.y - (grab.y - dragStart.midY) * factorVelocity
                motion.values[2].velocity = dragStart.width * factorVelocity
                motion.values[3].velocity = dragStart.height * factorVelocity
                motion.values[4].velocity = dragZoom * factorVelocity
            }
            let dismiss = pan.state == .ended && (translation.x + velocity.x * 0.16 > destination.width * 0.3 || translation.y + velocity.y * 0.16 > destination.height * 0.2)
            onDragEnd?(dismiss)
        default: break
        }
    }
}

private extension UIView {
    func descendant(identifier: String) -> UIView? {
        if accessibilityIdentifier == identifier { return self }
        for child in subviews { if let result = child.descendant(identifier: identifier) { return result } }
        return nil
    }
    func firstDescendant<T: UIView>(of type: T.Type) -> T? {
        if let result = self as? T { return result }
        for child in subviews { if let result = child.firstDescendant(of: type) { return result } }
        return nil
    }
}
