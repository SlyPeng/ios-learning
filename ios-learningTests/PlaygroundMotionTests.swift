import Testing
import Foundation
import UIKit
@testable import ios_learning

struct PlaygroundMotionTests {
    @MainActor
    @Test func tappingDuringSpringResumesSettling() async throws {
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        let controller = UIViewController()
        window.rootViewController = controller
        window.isHidden = false
        defer { window.isHidden = true }

        let surface = MomentumSurfaceView(frame: CGRect(x: 0, y: 0, width: 300, height: 300))
        controller.view.addSubview(surface)
        surface.layoutIfNeeded()
        let tile = try #require(surface.subviews.first { $0.accessibilityIdentifier == "momentum.tile" })
        var landed: String?
        surface.onSnap = { landed = $0 }
        let action = try #require(tile.accessibilityCustomActions?.last)
        #expect(action.actionHandler?(action) == true)
        try await Task.sleep(for: .milliseconds(100))

        let visible = try #require(tile.layer.presentation()?.frame)
        #expect(surface.hitTest(CGPoint(x: 244, y: 244), with: nil) !== tile)
        #expect(surface.hitTest(CGPoint(x: visible.midX, y: visible.midY), with: nil) === tile)
        tile.touchesEnded([], with: nil)
        try await Task.sleep(for: .seconds(1))

        #expect(landed == "右下")
        #expect(abs(tile.center.x - 244) < 1)
        #expect(abs(tile.center.y - 244) < 1)
    }

    @Test func projectionUsesVelocityAndDirection() {
        #expect(PlaygroundMotion.projected(100, velocity: 0) == 100)
        #expect(PlaygroundMotion.projected(100, velocity: 800) > 400)
        #expect(PlaygroundMotion.projected(100, velocity: -800) < 0)
    }

    @Test func draggingWithinBoundsTracksExactly() {
        for position: CGFloat in [56, 100, 180, 244] {
            #expect(PlaygroundMotion.resisted(position, lower: 56, upper: 244, dimension: 300) == position)
        }
    }

    @Test func overshootHasContinuousSymmetricResistance() {
        let near = PlaygroundMotion.resisted(254, lower: 56, upper: 244, dimension: 300) - 244
        let far = PlaygroundMotion.resisted(344, lower: 56, upper: 244, dimension: 300) - 244
        let opposite = 56 - PlaygroundMotion.resisted(-44, lower: 56, upper: 244, dimension: 300)
        #expect(near > 0 && near < 10)
        #expect(far > near && far < 100)
        #expect(far / 100 < near / 10)
        #expect(abs(far - opposite) < 0.0001)
    }
}
