import SwiftUI
import Observation
import QuartzCore
import UIKit

struct CallPose {
    var progress: CGFloat = 0
    var offset: CGSize = .zero
    var scale: CGFloat = 1
}

struct CallSpring {
    var value: CGFloat
    var velocity: CGFloat = 0
    var target: CGFloat

    mutating func advance(by time: CGFloat, response: CGFloat, damping: CGFloat) {
        let frequency = 2 * CGFloat.pi / response
        let acceleration = frequency * frequency * (target - value) - 2 * damping * frequency * velocity
        velocity += acceleration * time
        value += velocity * time
    }

    func settled(tolerance: CGFloat) -> Bool {
        abs(value - target) < tolerance && abs(velocity) < tolerance * 10
    }
}

enum CallGestureDecision {
    static func canBeginReturn(startX: CGFloat, leftEdge: CGFloat, translation: CGSize) -> Bool {
        let inset = startX - leftEdge
        return inset >= 0 && inset <= 28 && translation.width > abs(translation.height)
    }
    static let distanceThreshold: CGFloat = 0.28
    static let dragResistance: CGFloat = 0.64
    static func shouldDismiss(translation: CGSize, velocity: CGSize, width: CGFloat) -> Bool {
        // A deliberate reversal keeps the card, even after crossing the distance threshold.
        if velocity.width < -250 { return false }
        let projected = translation.width + velocity.width * 0.16
        return translation.width > 12 && (translation.width > width * distanceThreshold || projected > width * 0.38)
    }
}

struct CallReturnFeedback {
    private var fired = false

    mutating func shouldFire(translation: CGSize, width: CGFloat) -> Bool {
        guard !fired, translation.width > 12,
              translation.width > width * CallGestureDecision.distanceThreshold else { return false }
        return fireIfNeeded()
    }

    mutating func fireIfNeeded() -> Bool {
        guard !fired else { return false }
        fired = true
        return true
    }
}

@MainActor
@Observable
final class CallTransition {
    private(set) var pose = CallPose()
    private(set) var isVisible = false
    private(set) var isDragging = false
    private(set) var isClosing = false
    private(set) var reducedMotion = false
    private(set) var fade: CGFloat = 1

    @ObservationIgnored private var progress = CallSpring(value: 0, target: 0)
    @ObservationIgnored private var x = CallSpring(value: 0, target: 0)
    @ObservationIgnored private var y = CallSpring(value: 0, target: 0)
    @ObservationIgnored private var scale = CallSpring(value: 1, target: 1)
    @ObservationIgnored private var link: CADisplayLink?
    @ObservationIgnored private var clock: CallDisplayClock?
    @ObservationIgnored private var lastTime: CFTimeInterval = 0
    @ObservationIgnored private var startPose = CallPose()
    @ObservationIgnored private var grabVector = CGSize.zero
    @ObservationIgnored private var translation = CGSize.zero
    @ObservationIgnored private var viewportWidth: CGFloat = 1
    @ObservationIgnored private var response: CGFloat = 0.34
    @ObservationIgnored private var damping: CGFloat = 0.86
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var returnFeedback = CallReturnFeedback()
    @ObservationIgnored private let thresholdImpact = UIImpactFeedbackGenerator(style: .heavy)

    func open(reduceMotion: Bool) {
        generation += 1
        stopClock()
        reducedMotion = reduceMotion
        isVisible = true
        isClosing = false
        isDragging = false
        pose = CallPose(progress: reduceMotion ? 1 : 0)
        fade = reduceMotion ? 0 : 1
        if reduceMotion {
            withAnimation(.easeOut(duration: 0.15)) { fade = 1 }
        } else {
            animate(to: 1)
        }
    }

    func beginDrag(at location: CGPoint, page: CGRect, width: CGFloat) {
        generation += 1
        stopClock()
        isClosing = false
        isDragging = true
        startPose = pose
        translation = .zero
        returnFeedback = CallReturnFeedback()
        thresholdImpact.prepare()
        viewportWidth = max(width, 1)
        grabVector = CGSize(width: location.x - page.midX, height: location.y - page.midY)
        if reducedMotion {
            withAnimation(.easeOut(duration: 0.12)) { fade = 1 }
        }
    }

    func drag(by value: CGSize) {
        guard isDragging else { return }
        translation = value
        if returnFeedback.shouldFire(translation: value, width: viewportWidth) {
            thresholdImpact.impactOccurred(intensity: 1)
        }
        guard !reducedMotion else { return }
        let resisted = CGSize(width: value.width * CallGestureDecision.dragResistance,
                              height: value.height * CallGestureDecision.dragResistance)
        let distance = hypot(resisted.width, resisted.height)
        let nextScale = max(0.74, startPose.scale - distance / (viewportWidth * 0.6) * 0.25)
        // Retain the grab-point correction while giving the page a little resistance.
        let correction = 1 - nextScale / startPose.scale
        pose = CallPose(
            progress: startPose.progress,
            offset: CGSize(
                width: startPose.offset.width + resisted.width + grabVector.width * correction,
                height: startPose.offset.height + resisted.height + grabVector.height * correction
            ),
            scale: nextScale
        )
    }

    func endDrag(velocity: CGSize, cancelled: Bool = false) {
        guard isDragging else { return }
        isDragging = false
        let close = !cancelled && CallGestureDecision.shouldDismiss(translation: translation, velocity: velocity, width: viewportWidth)
        if close && returnFeedback.fireIfNeeded() {
            thresholdImpact.impactOccurred(intensity: 1)
        }
        if reducedMotion {
            if close { dismiss() }
            return
        }

        let resisted = CGSize(width: translation.width * CallGestureDecision.dragResistance,
                              height: translation.height * CallGestureDecision.dragResistance)
        let release = CGSize(width: velocity.width * CallGestureDecision.dragResistance,
                             height: velocity.height * CallGestureDecision.dragResistance)
        let distance = hypot(resisted.width, resisted.height)
        var scaleVelocity: CGFloat = 0
        if distance > 1, pose.scale > 0.74 {
            scaleVelocity = -(resisted.width * release.width + resisted.height * release.height)
                / distance / (viewportWidth * 0.6) * 0.25
        }
        let inherited = CGSize(
            width: release.width - grabVector.width * scaleVelocity / startPose.scale,
            height: release.height - grabVector.height * scaleVelocity / startPose.scale
        )
        animate(to: close ? 0 : 1, velocity: inherited, scaleVelocity: scaleVelocity)
    }

    func dismiss() {
        guard isVisible else { return }
        generation += 1
        let closingGeneration = generation
        isDragging = false
        if reducedMotion {
            isClosing = true
            withAnimation(.easeOut(duration: 0.15), completionCriteria: .removed) {
                fade = 0
            } completion: { [weak self] in
                guard let self, self.isClosing, self.generation == closingGeneration else { return }
                self.pose = CallPose()
                self.isVisible = false
            }
        } else {
            animate(to: 0)
        }
    }

    func cancelDrag() { endDrag(velocity: .zero, cancelled: true) }

    func finishWhenHidden() {
        generation += 1
        stopClock()
        isVisible = false
        isDragging = false
        isClosing = false
        pose = CallPose()
    }

    private func animate(to target: CGFloat, velocity: CGSize? = nil, scaleVelocity: CGFloat? = nil) {
        let continuing = link != nil
        stopClock()
        isClosing = target == 0
        response = isClosing ? 0.3 : 0.36
        damping = isClosing ? 0.82 : 0.88
        progress = CallSpring(value: pose.progress, velocity: continuing ? progress.velocity : 0, target: target)
        x = CallSpring(value: pose.offset.width, velocity: velocity?.width ?? (continuing ? x.velocity : 0), target: 0)
        y = CallSpring(value: pose.offset.height, velocity: velocity?.height ?? (continuing ? y.velocity : 0), target: 0)
        scale = CallSpring(value: pose.scale, velocity: scaleVelocity ?? (continuing ? scale.velocity : 0), target: 1)
        let clock = CallDisplayClock(owner: self)
        let link = CADisplayLink(target: clock, selector: #selector(CallDisplayClock.tick(_:)))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        self.clock = clock
        self.link = link
        lastTime = 0
        link.add(to: .main, forMode: .common)
    }

    fileprivate func tick(_ display: CADisplayLink) {
        var remaining = CGFloat(lastTime == 0 ? display.duration : min(display.timestamp - lastTime, 1.0 / 30))
        lastTime = display.timestamp
        // Bounded substeps keep the spring stable on both 60 Hz and 120 Hz displays.
        while remaining > 0 {
            let step = min(remaining, 1.0 / 120)
            progress.advance(by: step, response: response, damping: damping)
            x.advance(by: step, response: response, damping: damping)
            y.advance(by: step, response: response, damping: damping)
            scale.advance(by: step, response: response, damping: damping)
            remaining -= step
        }
        pose = CallPose(progress: progress.value, offset: CGSize(width: x.value, height: y.value), scale: max(scale.value, 0.1))
        if progress.settled(tolerance: 0.001), x.settled(tolerance: 0.1), y.settled(tolerance: 0.1), scale.settled(tolerance: 0.001) {
            pose = CallPose(progress: progress.target)
            stopClock()
            if isClosing { isVisible = false }
        }
    }

    private func stopClock() {
        link?.invalidate()
        link = nil
        clock = nil
    }
}

@MainActor
private final class CallDisplayClock {
    weak var owner: CallTransition?

    init(owner: CallTransition) { self.owner = owner }

    @objc func tick(_ link: CADisplayLink) {
        guard let owner else { link.invalidate(); return }
        owner.tick(link)
    }
}
