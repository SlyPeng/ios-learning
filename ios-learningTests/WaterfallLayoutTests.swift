import Testing
import CoreGraphics
@testable import ios_learning

struct WaterfallLayoutTests {
    @Test func placesEachItemIntoTheShortestColumn() {
        let solver = WaterfallColumnSolver(columns: 2, spacing: 10)
        let result = solver.frames(
            for: [
                CGSize(width: 100, height: 100),
                CGSize(width: 100, height: 60),
                CGSize(width: 100, height: 40)
            ],
            in: 210
        )

        #expect(result.frames.count == 3)
        #expect(result.frames[0] == CGRect(x: 0, y: 0, width: 100, height: 100))
        #expect(result.frames[1] == CGRect(x: 110, y: 0, width: 100, height: 60))
        // 第二列更矮，第三张卡片接在它下面。
        #expect(result.frames[2] == CGRect(x: 110, y: 70, width: 100, height: 40))
        // 高度取最高的一列，并去掉末尾多算的一次间距。
        #expect(result.height == 110)
    }

    @Test func columnsShareWidthAndRespectSpacing() {
        let solver = WaterfallColumnSolver(columns: 2, spacing: 10)
        let result = solver.frames(for: [CGSize(width: 0, height: 30), CGSize(width: 0, height: 30)], in: 210)

        #expect(result.frames[0].width == 100)
        #expect(result.frames[1].width == 100)
        #expect(result.frames[1].minX - result.frames[0].maxX == 10)
    }

    @Test func unequalHeightsStackIndependentlyPerColumn() {
        let solver = WaterfallColumnSolver(columns: 2, spacing: 0)
        let result = solver.frames(
            for: [
                CGSize(width: 0, height: 10),
                CGSize(width: 0, height: 10),
                CGSize(width: 0, height: 10),
                CGSize(width: 0, height: 10)
            ],
            in: 200
        )

        #expect(result.frames.map(\.minX) == [0, 100, 0, 100])
        #expect(result.frames.map(\.minY) == [0, 0, 10, 10])
        #expect(result.height == 20)
    }

    @Test func singleColumnStacksVertically() {
        let solver = WaterfallColumnSolver(columns: 1, spacing: 10)
        let result = solver.frames(for: [CGSize(width: 0, height: 30), CGSize(width: 0, height: 50)], in: 200)

        #expect(result.frames.map(\.minX) == [0, 0])
        #expect(result.frames.map(\.minY) == [0, 40])
        #expect(result.height == 90)
    }

    @Test func emptyOrInvalidWidthProducesNothing() {
        let solver = WaterfallColumnSolver(columns: 2, spacing: 10)
        #expect(solver.frames(for: [], in: 200).frames.isEmpty)
        #expect(solver.frames(for: [], in: 200).height == 0)
        #expect(solver.frames(for: [CGSize(width: 0, height: 40)], in: 0).height == 0)

        // 列数至少为 1，避免出现除零。
        let degenerate = WaterfallColumnSolver(columns: 0, spacing: 10)
        #expect(degenerate.frames(for: [CGSize(width: 0, height: 40)], in: 200).frames.count == 1)
    }
}
