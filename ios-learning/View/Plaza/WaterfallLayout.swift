//
//  WaterfallLayout.swift
//  ios-learning
//
//  双列瀑布流布局（类似小红书的信息流）。
//

import SwiftUI

/// 瀑布流的纯计算部分：把一组尺寸按「最短列优先」分配到各列。
///
/// 单独抽出来是为了能脱离 SwiftUI 单独测试，`WaterfallLayout` 只负责测量和摆放。
struct WaterfallColumnSolver {
    var columns: Int = 2
    var spacing: CGFloat = 12

    struct Result {
        /// 每个子视图相对瀑布流左上角的 frame。
        var frames: [CGRect]
        /// 整体高度（已减去最后一行的间距）。
        var height: CGFloat
    }

    func frames(for sizes: [CGSize], in width: CGFloat) -> Result {
        let columnCount = max(columns, 1)
        guard width > 0, !sizes.isEmpty else { return Result(frames: [], height: 0) }

        let columnWidth = max((width - spacing * CGFloat(columnCount - 1)) / CGFloat(columnCount), 1)
        var heights = [CGFloat](repeating: 0, count: columnCount)
        var result: [CGRect] = []
        result.reserveCapacity(sizes.count)

        for size in sizes {
            // 找到当前最矮的一列，同高时优先靠左，保证结果稳定。
            let column = heights.indices.min { heights[$0] < heights[$1] } ?? 0
            result.append(CGRect(
                x: CGFloat(column) * (columnWidth + spacing),
                y: heights[column],
                width: columnWidth,
                height: max(size.height, 0)
            ))
            heights[column] += max(size.height, 0) + spacing
        }

        let tallest = heights.max() ?? 0
        return Result(frames: result, height: max(tallest - spacing, 0))
    }
}

/// 双列瀑布流布局容器。
///
/// 用法和 `LazyVGrid` 类似，但每一列独立向下堆叠，卡片可以有不同的高度：
///
/// ```swift
/// WaterfallLayout(columns: 2, spacing: 12) {
///     ForEach(items) { PlazaItemCell(item: $0) }
/// }
/// ```
///
/// - Note: `Layout` 会一次性测量所有子视图，内容很多时请留意性能。
struct WaterfallLayout: Layout {
    var columns: Int = 2
    var spacing: CGFloat = 12

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let width = proposal.width ?? 0
        let sizes = measure(subviews, width: width)
        return CGSize(
            width: width,
            height: WaterfallColumnSolver(columns: columns, spacing: spacing).frames(for: sizes, in: width).height
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        let sizes = measure(subviews, width: bounds.width)
        let result = WaterfallColumnSolver(columns: columns, spacing: spacing).frames(for: sizes, in: bounds.width)

        for (index, subview) in subviews.enumerated() where index < result.frames.count {
            let frame = result.frames[index]
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                anchor: .topLeading,
                proposal: ProposedViewSize(frame.size)
            )
        }
    }

    /// 用列宽测量每个子视图，宽度统一由列宽决定，高度交给子视图自己算。
    private func measure(_ subviews: Subviews, width: CGFloat) -> [CGSize] {
        guard width > 0 else { return subviews.map { $0.sizeThatFits(.unspecified) } }

        let columnCount = max(columns, 1)
        let columnWidth = max((width - spacing * CGFloat(columnCount - 1)) / CGFloat(columnCount), 1)
        return subviews.map { subview in
            var size = subview.sizeThatFits(ProposedViewSize(width: columnWidth, height: nil))
            size.width = columnWidth
            return size
        }
    }
}
