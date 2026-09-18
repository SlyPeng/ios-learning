import Testing
import SwiftData
import Foundation
import CoreGraphics
import UIKit
@testable import ios_learning

struct DishTests {
    @MainActor @Test func enlargedViewportCanCenterOuterDishAtMinimumZoom() throws {
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        let controller = UIViewController()
        window.rootViewController = controller
        window.isHidden = false
        defer { window.isHidden = true }
        let canvas = DishConstellationView(frame: .zero)
        controller.view.addSubview(canvas)
        canvas.reduceMotion = true
        let dishes = Dish.examples()
        canvas.update(dishes: dishes, hidden: nil)
        canvas.frame = CGRect(x: 0, y: 0, width: 1024, height: 1366)
        canvas.layoutIfNeeded()
        let dish = try #require(dishes.last)
        canvas.focus(dish.id, animated: false)
        canvas.zoom(by: canvas.minimumZoomScale / canvas.zoomScale)
        let frame = try #require(canvas.dishFrame(dish.id))
        #expect(abs(frame.midX - 512) < 1)
        #expect(abs(frame.midY - 683) < 1)
    }

    @Test func lensShrinksIconsAndSpacingContinuously() {
        let center = DishLens.values(distance: 0, radius: 240)
        let middle = DishLens.values(distance: 180, radius: 240)
        let edge = DishLens.values(distance: 500, radius: 240)
        #expect(center.scale == 1.08 && center.position == 1.08)
        #expect(center.scale > middle.scale && middle.scale > edge.scale)
        #expect(edge.scale >= 0.58 && edge.position < middle.position)
        #expect(edge.position >= edge.scale)
        #expect(DishLens.values(distance: 500, radius: 240, reducedMotion: true).scale == 1)
    }

    @MainActor @Test func everyScrollBoundaryCentersTheOutermostDish() throws {
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        let controller = UIViewController()
        window.rootViewController = controller
        window.isHidden = false
        defer { window.isHidden = true }
        let canvas = DishConstellationView(frame: CGRect(x: 0, y: 0, width: 393, height: 740))
        controller.view.addSubview(canvas)
        let dishes = Dish.examples()
        canvas.update(dishes: dishes, hidden: nil)
        canvas.layoutIfNeeded()
        for scale: CGFloat in [0.55, 1.15, 2] {
            canvas.setZoomScale(scale, animated: false)
            let lower = CGPoint(x: -canvas.contentInset.left, y: -canvas.contentInset.top)
            let upper = CGPoint(x: canvas.contentSize.width - canvas.bounds.width + canvas.contentInset.right,
                                y: canvas.contentSize.height - canvas.bounds.height + canvas.contentInset.bottom)
            canvas.contentOffset = lower
            let leading = dishes.compactMap { canvas.dishFrame($0.id) }
            #expect(abs((leading.map(\.midX).min() ?? 0) - 196.5) < 1)
            #expect(abs((leading.map(\.midY).min() ?? 0) - 370) < 1)
            canvas.contentOffset = upper
            let trailing = dishes.compactMap { canvas.dishFrame($0.id) }
            #expect(abs((trailing.map(\.midX).max() ?? 0) - 196.5) < 1)
            #expect(abs((trailing.map(\.midY).max() ?? 0) - 370) < 1)
        }
    }

    @Test func honeycombKeepsDistinctStableSlots() {
        let points = (0..<127).map { DishHexLayout.point(at: $0) }
        for i in points.indices {
            for j in points.indices where j > i {
                #expect(hypot(points[i].x - points[j].x, points[i].y - points[j].y) > 113)
            }
        }
        #expect(points[0] == .zero)
        for point in points[1...6] { #expect(abs(hypot(point.x, point.y) - 114) < 0.001) }
    }

    @MainActor @Test func draftRequiresRecipeAndPersistsAllFields() throws {
        var draft = DishDraft()
        #expect(!draft.isValid)
        draft.use(Dish.examples()[2])
        #expect(draft.isValid)
        draft.name = "  自制豆腐  "
        let container = try ModelContainer(for: Dish.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = ModelContext(container)
        context.insert(draft.makeDish(position: 12))
        try context.save()
        let freshContext = ModelContext(container)
        let saved = try #require(freshContext.fetch(FetchDescriptor<Dish>()).first)
        #expect(saved.name == "自制豆腐")
        #expect(saved.position == 12)
        #expect(saved.ingredients == draft.ingredients)
        #expect(saved.method == draft.method)
        #expect(saved.spice == draft.spice)
        draft.method = " \n "
        #expect(!draft.isValid)
    }
}
