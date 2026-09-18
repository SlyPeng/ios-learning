import Testing
import SwiftUI
@testable import ios_learning

struct CallTransitionTests {
    @Test func returnRequiresRightwardStartAtLeftEdge() {
        #expect(CallGestureDecision.canBeginReturn(startX: 20, leftEdge: 0, translation: CGSize(width: 12, height: 3)))
        #expect(!CallGestureDecision.canBeginReturn(startX: 120, leftEdge: 0, translation: CGSize(width: 40, height: 0)))
        #expect(!CallGestureDecision.canBeginReturn(startX: 20, leftEdge: 0, translation: CGSize(width: 3, height: 20)))
        #expect(!CallGestureDecision.canBeginReturn(startX: 20, leftEdge: 0, translation: CGSize(width: -12, height: 0)))
    }

    @Test func fastReturnFeedbackIsNotLostOrDuplicated() {
        var feedback = CallReturnFeedback()
        let duringDrag = feedback.shouldFire(translation: CGSize(width: 40, height: 0), width: 400)
        #expect(!duringDrag)
        #expect(CallGestureDecision.shouldDismiss(translation: CGSize(width: 40, height: 0), velocity: CGSize(width: 900, height: 0), width: 400))
        let onRelease = feedback.fireIfNeeded()
        let repeated = feedback.fireIfNeeded()
        #expect(onRelease)
        #expect(!repeated)
    }

    @Test func returnFeedbackFiresOnceAtDistanceThreshold() {
        var feedback = CallReturnFeedback()
        let results = [
            feedback.shouldFire(translation: CGSize(width: 100, height: 200), width: 400),
            feedback.shouldFire(translation: CGSize(width: 113, height: 0), width: 400),
            feedback.shouldFire(translation: CGSize(width: 160, height: 0), width: 400),
            feedback.shouldFire(translation: .zero, width: 400),
            feedback.shouldFire(translation: CGSize(width: 120, height: 0), width: 400)
        ]
        #expect(results == [false, true, false, false, false])
        feedback = CallReturnFeedback()
        let firesOnNextGesture = feedback.shouldFire(translation: CGSize(width: 120, height: 0), width: 400)
        #expect(firesOnNextGesture)
    }

    @MainActor @Test func dragHasResistanceWithoutChangingReturnThreshold() async throws {
        let transition = CallTransition()
        defer { transition.finishWhenHidden() }
        transition.open(reduceMotion: false)
        try await Task.sleep(for: .seconds(1))
        transition.beginDrag(at: CGPoint(x: 200, y: 400), page: CGRect(x: 0, y: 0, width: 400, height: 800), width: 400)
        transition.drag(by: CGSize(width: 120, height: 40))
        #expect(transition.pose.offset.width > 0 && transition.pose.offset.width < 120)
        #expect(transition.pose.offset.height > 0 && transition.pose.offset.height < 40)
        transition.endDrag(velocity: .zero)
        #expect(transition.isClosing)
    }

    @Test func springPreservesVelocityBeforeReturning() {
        var spring = CallSpring(value: 50, velocity: 600, target: 0)
        spring.advance(by: 1.0 / 120, response: 0.3, damping: 0.82)
        #expect(spring.value > 50)
        for _ in 0..<240 { spring.advance(by: 1.0 / 120, response: 0.3, damping: 0.82) }
        #expect(spring.settled(tolerance: 0.01))
    }

    @Test func shortFlickClosesButReversalKeepsCard() {
        #expect(CallGestureDecision.shouldDismiss(translation: CGSize(width: 40, height: 30), velocity: CGSize(width: 900, height: 0), width: 400))
        #expect(!CallGestureDecision.shouldDismiss(translation: CGSize(width: 160, height: 30), velocity: CGSize(width: -400, height: 0), width: 400))
        #expect(!CallGestureDecision.shouldDismiss(translation: CGSize(width: 5, height: 180), velocity: .zero, width: 400))
    }

    @MainActor
    @Test func openingAndClosingCanBeInterrupted() async throws {
        let transition = CallTransition()
        defer { transition.finishWhenHidden() }
        transition.open(reduceMotion: false)
        try await Task.sleep(for: .milliseconds(100))
        let visiblePose = transition.pose
        let page = CGRect(x: 0, y: 0, width: 400, height: 800)
        transition.beginDrag(at: CGPoint(x: 80, y: 100), page: page, width: 400)
        #expect(transition.pose.progress == visiblePose.progress)
        transition.drag(by: CGSize(width: 30, height: 20))
        transition.endDrag(velocity: .zero)
        try await Task.sleep(for: .seconds(1))
        #expect(transition.isVisible)
        #expect(abs(transition.pose.progress - 1) < 0.01)

        transition.dismiss()
        try await Task.sleep(for: .milliseconds(80))
        let closingPose = transition.pose
        transition.beginDrag(at: CGPoint(x: 80, y: 100), page: page, width: 400)
        #expect(transition.pose.progress == closingPose.progress)
        transition.cancelDrag()
        try await Task.sleep(for: .seconds(1))
        #expect(transition.isVisible)
        #expect(abs(transition.pose.progress - 1) < 0.01)
        transition.dismiss()
        try await Task.sleep(for: .seconds(1))
        #expect(!transition.isVisible)
    }

    @MainActor
    @Test func reducedMotionUsesStaticGeometry() async throws {
        let transition = CallTransition()
        defer { transition.finishWhenHidden() }
        transition.open(reduceMotion: true)
        transition.beginDrag(at: CGPoint(x: 40, y: 40), page: CGRect(x: 0, y: 0, width: 400, height: 800), width: 400)
        transition.drag(by: CGSize(width: 160, height: 80))
        #expect(transition.pose.progress == 1)
        #expect(transition.pose.offset == .zero)
        #expect(transition.pose.scale == 1)
        transition.dismiss()
        try await Task.sleep(for: .milliseconds(350))
        #expect(!transition.isVisible)
        #expect(transition.pose.progress == 0)
    }
}
