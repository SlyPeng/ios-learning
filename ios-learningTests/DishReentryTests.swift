import Testing
import UIKit
@testable import ios_learning

struct DishReentryTests {
    @MainActor @Test func peripheralDishRoundTripPreservesTableViewport() throws {
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        let presenter = UIViewController()
        window.rootViewController = presenter
        window.isHidden = false
        let canvas = DishConstellationView(frame: window.bounds)
        presenter.view.addSubview(canvas)
        let dishes = Dish.examples()
        canvas.update(dishes: dishes, hidden: nil)
        canvas.layoutIfNeeded()
        defer { canvas.detailStage.removeAll(); window.isHidden = true }
        canvas.zoom(by: 0.8)
        canvas.contentOffset.x += 35
        canvas.contentOffset.y += 25
        for dish in dishes.prefix(7) {
            let field = try #require(canvas.subviews.first(where: { $0.subviews.contains(where: { $0 is UIButton }) }))
            let button = try #require(field.subviews.first(where: { $0.accessibilityIdentifier == "dish.\(dish.name)" }) as? UIButton)
            let before = try #require(canvas.dishFrame(dish.id))
            let offset = canvas.contentOffset
            let zoom = canvas.zoomScale
            button.sendActions(for: .touchUpInside)
            let card = try #require(canvas.detailStage.cards[dish.id])
            card.advance(1)
            #expect(!canvas.isScrollEnabled)
            // Simulate a layout adjustment underneath the full-screen recipe.
            canvas.contentOffset.x += 23
            canvas.detailStage.close(dish.id)
            #expect(canvas.isScrollEnabled)
            card.advance(1)
            #expect(canvas.contentOffset == offset)
            #expect(canvas.zoomScale == zoom)
            #expect(canvas.dishFrame(dish.id) == before)
            #expect(abs(card.motion.rect.midX - before.midX) < 0.01)
            #expect(abs(card.motion.rect.midY - before.midY) < 0.01)
            canvas.detailStage.removeAll()
        }
    }

    @MainActor @Test func returningDishMovesWithTableWithoutSpringLag() throws {
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        let presenter = UIViewController()
        window.rootViewController = presenter
        window.isHidden = false
        presenter.view.layoutIfNeeded()
        let stage = DishDetailStage()
        defer { stage.removeAll(); window.isHidden = true }
        let source = UIImageView(frame: CGRect(x: 100, y: 300, width: 100, height: 100))
        presenter.view.addSubview(source)
        let dish = Dish.examples()[0]
        stage.open(dish, from: source, reduceMotion: false)
        let card = try #require(stage.cards[dish.id])
        card.advance(1)
        stage.close(dish.id)
        card.advance(0.1)
        let before = card.motion.values
        source.frame = CGRect(x: 155, y: 270, width: 80, height: 80)
        stage.synchronizeClosingCards()
        #expect(abs(card.motion.rect.midX - (before[0].value + 45)) < 0.001)
        #expect(abs(card.motion.rect.midY - (before[1].value - 40)) < 0.001)
        for index in 0..<5 {
            let after = card.motion.values[index]
            #expect(abs((after.value - after.target) - (before[index].value - before[index].target)) < 0.001)
            #expect(after.velocity == before[index].velocity)
        }
        // Continuous panning must not keep the return spring alive or leave it behind the plate.
        for _ in 0..<120 {
            source.center.x += 2
            stage.synchronizeClosingCards()
            card.advance(1.0 / 120)
        }
        #expect(card.motion.settled)
        #expect(abs(card.motion.rect.midX - source.center.x) < 0.001)
    }

    @MainActor @Test(arguments: [true, false])
    func nextDishStartsBeforePreviousReturnFinishes(reduceMotion: Bool) throws {
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        let presenter = UIViewController()
        window.rootViewController = presenter
        window.isHidden = false
        presenter.view.layoutIfNeeded()
        let stage = DishDetailStage()
        defer { stage.removeAll(); window.isHidden = true }
        let dishes = Dish.examples()
        let first = UIButton(frame: CGRect(x: 30, y: 250, width: 100, height: 100))
        let second = UIButton(frame: CGRect(x: 180, y: 250, width: 100, height: 100))
        presenter.view.addSubview(first)
        presenter.view.addSubview(second)
        let firstImage = UIImageView(frame: first.bounds)
        let secondImage = UIImageView(frame: second.bounds)
        first.addSubview(firstImage)
        second.addSubview(secondImage)
        second.addAction(UIAction { _ in stage.open(dishes[1], from: secondImage, reduceMotion: reduceMotion) }, for: .touchUpInside)
        stage.open(dishes[0], from: firstImage, reduceMotion: reduceMotion)
        let outgoing = try #require(stage.cards[dishes[0].id])
        outgoing.advance(0.5)
        stage.close(dishes[0].id)
        // No clock tick, completion callback, or sleep: the next physical hit already reaches the table.
        #expect(window.hitTest(second.convert(CGPoint(x: 50, y: 50), to: window), with: nil) === second)
        second.sendActions(for: .touchUpInside)
        #expect(stage.activeID == dishes[1].id)
        #expect(stage.cards[dishes[1].id] != nil)
        #expect(outgoing.closing && !outgoing.motion.settled)
        #expect(stage.cards.count == 2)
        #expect(presenter.presentedViewController == nil)
    }

    @MainActor @Test func reopeningSameDishPreservesLivePoseAndVelocity() throws {
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        let presenter = UIViewController()
        window.rootViewController = presenter
        window.isHidden = false
        presenter.view.layoutIfNeeded()
        let stage = DishDetailStage()
        defer { stage.removeAll(); window.isHidden = true }
        let source = UIImageView(frame: CGRect(x: 100, y: 300, width: 100, height: 100))
        presenter.view.addSubview(source)
        let dish = Dish.examples()[0]
        stage.open(dish, from: source, reduceMotion: false)
        let card = try #require(stage.cards[dish.id])
        card.advance(0.5)
        stage.close(dish.id)
        card.advance(0.06)
        let before = card.motion.values
        stage.open(dish, from: source, reduceMotion: false)
        #expect(stage.cards[dish.id] === card)
        #expect(!card.closing)
        for index in before.indices {
            #expect(card.motion.values[index].value == before[index].value)
            #expect(card.motion.values[index].velocity == before[index].velocity)
        }
        #expect(card.motion.values[5].target == 1)
        #expect(card.motion.values[5].velocity < 0)
        card.advance(1)
        let surface = try #require(card.view.superview)
        surface.frame = CGRect(x: 0, y: 0, width: 740, height: 393)
        surface.setNeedsLayout()
        surface.layoutIfNeeded()
        #expect(card.motion.rect.size == CGSize(width: 740, height: 393))
        #expect(card.view.bounds.size == CGSize(width: 740, height: 393))
    }
}
