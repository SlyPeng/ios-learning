//
//  CardTransition.swift
//  ios-learning
//
//  通用的“共享元素”卡片转场引擎：列表里的一个小卡片展开成整页，向右拖动再收回去。
//  最初为 Call 页面实现，广场信息流复用同一套物理弹簧与手势判定。
//

import SwiftUI
import Observation
import QuartzCore
import UIKit

struct CardPose {
    var progress: CGFloat = 0
    var offset: CGSize = .zero
    var scale: CGFloat = 1
}

struct CardSpring {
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

enum CardGestureDecision {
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

struct CardReturnFeedback {
    private var fired = false

    mutating func shouldFire(translation: CGSize, width: CGFloat) -> Bool {
        guard !fired, translation.width > 12,
              translation.width > width * CardGestureDecision.distanceThreshold else { return false }
        return fireIfNeeded()
    }

    mutating func fireIfNeeded() -> Bool {
        guard !fired else { return false }
        fired = true
        return true
    }
}

/// 起点矩形与终点矩形之间的插值与缩放，供 Call 与广场的共享元素卡片复用。
enum CardGeometry {
    static func interpolate(_ start: CGRect, _ end: CGRect, progress: CGFloat) -> CGRect {
        CGRect(
            x: start.minX + (end.minX - start.minX) * progress,
            y: start.minY + (end.minY - start.minY) * progress,
            width: max(1, start.width + (end.width - start.width) * progress),
            height: max(1, start.height + (end.height - start.height) * progress)
        )
    }

    static func transform(_ rect: CGRect, basePage: CGRect, pose: CardPose) -> CGRect {
        let scale = pose.scale
        return CGRect(
            x: basePage.midX + (rect.minX - basePage.midX) * scale + pose.offset.width,
            y: basePage.midY + (rect.minY - basePage.midY) * scale + pose.offset.height,
            width: rect.width * scale,
            height: rect.height * scale
        )
    }
}

@MainActor
@Observable
final class CardTransition {
    private(set) var pose = CardPose()
    private(set) var isVisible = false
    private(set) var isDragging = false
    private(set) var isClosing = false
    private(set) var reducedMotion = false
    private(set) var fade: CGFloat = 1

    @ObservationIgnored private var progress = CardSpring(value: 0, target: 0)
    @ObservationIgnored private var x = CardSpring(value: 0, target: 0)
    @ObservationIgnored private var y = CardSpring(value: 0, target: 0)
    @ObservationIgnored private var scale = CardSpring(value: 1, target: 1)
    @ObservationIgnored private var link: CADisplayLink?
    @ObservationIgnored private var clock: CardDisplayClock?
    @ObservationIgnored private var lastTime: CFTimeInterval = 0
    @ObservationIgnored private var startPose = CardPose()
    @ObservationIgnored private var grabVector = CGSize.zero
    @ObservationIgnored private var translation = CGSize.zero
    @ObservationIgnored private var viewportWidth: CGFloat = 1
    @ObservationIgnored private var response: CGFloat = 0.34
    @ObservationIgnored private var damping: CGFloat = 0.86
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var returnFeedback = CardReturnFeedback()
    @ObservationIgnored private let thresholdImpact = UIImpactFeedbackGenerator(style: .heavy)

    func open(reduceMotion: Bool) {
        generation += 1
        stopClock()
        reducedMotion = reduceMotion
        isVisible = true
        isClosing = false
        isDragging = false
        pose = CardPose(progress: reduceMotion ? 1 : 0)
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
        returnFeedback = CardReturnFeedback()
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
        let resisted = CGSize(width: value.width * CardGestureDecision.dragResistance,
                              height: value.height * CardGestureDecision.dragResistance)
        let distance = hypot(resisted.width, resisted.height)
        let nextScale = max(0.74, startPose.scale - distance / (viewportWidth * 0.6) * 0.25)
        // Retain the grab-point correction while giving the page a little resistance.
        let correction = 1 - nextScale / startPose.scale
        pose = CardPose(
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
        let close = !cancelled && CardGestureDecision.shouldDismiss(translation: translation, velocity: velocity, width: viewportWidth)
        if close && returnFeedback.fireIfNeeded() {
            thresholdImpact.impactOccurred(intensity: 1)
        }
        if reducedMotion {
            if close { dismiss() }
            return
        }

        let resisted = CGSize(width: translation.width * CardGestureDecision.dragResistance,
                              height: translation.height * CardGestureDecision.dragResistance)
        let release = CGSize(width: velocity.width * CardGestureDecision.dragResistance,
                             height: velocity.height * CardGestureDecision.dragResistance)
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
                self.pose = CardPose()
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
        pose = CardPose()
    }

    private func animate(to target: CGFloat, velocity: CGSize? = nil, scaleVelocity: CGFloat? = nil) {
        let continuing = link != nil
        stopClock()
        isClosing = target == 0
        response = isClosing ? 0.3 : 0.36
        damping = isClosing ? 0.82 : 0.88
        progress = CardSpring(value: pose.progress, velocity: continuing ? progress.velocity : 0, target: target)
        x = CardSpring(value: pose.offset.width, velocity: velocity?.width ?? (continuing ? x.velocity : 0), target: 0)
        y = CardSpring(value: pose.offset.height, velocity: velocity?.height ?? (continuing ? y.velocity : 0), target: 0)
        scale = CardSpring(value: pose.scale, velocity: scaleVelocity ?? (continuing ? scale.velocity : 0), target: 1)
        let clock = CardDisplayClock(owner: self)
        let link = CADisplayLink(target: clock, selector: #selector(CardDisplayClock.tick(_:)))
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
        pose = CardPose(progress: progress.value, offset: CGSize(width: x.value, height: y.value), scale: max(scale.value, 0.1))
        if progress.settled(tolerance: 0.001), x.settled(tolerance: 0.1), y.settled(tolerance: 0.1), scale.settled(tolerance: 0.001) {
            pose = CardPose(progress: progress.target)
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
private final class CardDisplayClock {
    weak var owner: CardTransition?

    init(owner: CardTransition) { self.owner = owner }

    @objc func tick(_ link: CADisplayLink) {
        guard let owner else { link.invalidate(); return }
        owner.tick(link)
    }
}

/// 卡片与列表行共用的按压反馈。
struct CardPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.7 : 1)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
    }
}

// MARK: - 旧命名兼容

typealias CallPose = CardPose
typealias CallSpring = CardSpring
typealias CallGestureDecision = CardGestureDecision
typealias CallReturnFeedback = CardReturnFeedback
typealias CallTransition = CardTransition
