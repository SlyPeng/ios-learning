import SwiftUI

@Observable
final class DishDetailAppearance {
    var contentOpacity: Double = 0

    static func opacity(at progress: CGFloat) -> Double {
        let t = min(max((progress - 0.3) / 0.5, 0), 1)
        return Double(t * t * (3 - 2 * t))
    }
}

struct DishDetail: View {
    let dish: Dish
    let onClose: () -> Void
    var topInset: CGFloat = 0
    var appearance: DishDetailAppearance
    let image: UIImage

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(alignment: .leading, spacing: 30) {
                    DishHeroImage(image: image)
                        .frame(height: min(geometry.size.width, 520))
                        .clipped()
                        .overlay(alignment: .bottom) {
                            LinearGradient(colors: [.clear, .black.opacity(0.62)], startPoint: .center, endPoint: .bottom)
                                .overlay(alignment: .bottomLeading) {
                                    VStack(alignment: .leading, spacing: 9) {
                                        Text("THE DAILY TABLE").font(.caption2.weight(.semibold)).tracking(3)
                                        Text(dish.name).font(.system(.largeTitle, design: .rounded).bold()).tracking(-1)
                                        Text(dish.flavor).font(.subheadline.weight(.medium))
                                    }
                                    .foregroundStyle(.white)
                                    .padding(28)
                                }
                                .allowsHitTesting(false)
                                .opacity(appearance.contentOpacity)
                        }

                    VStack(alignment: .leading, spacing: 32) {
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 0) { facts }
                            VStack(alignment: .leading, spacing: 20) { facts }
                        }
                        .padding(.vertical, 4)

                        Rectangle().fill(.primary.opacity(0.08)).frame(height: 1)
                        VStack(alignment: .leading, spacing: 18) {
                            sectionTitle("准备材料", caption: "INGREDIENTS")
                            ForEach(Array(dish.ingredientLines.enumerated()), id: \.offset) { _, ingredient in
                                HStack(spacing: 14) {
                                    Circle().fill(.orange.opacity(0.65)).frame(width: 5, height: 5)
                                    Text(ingredient).font(.body)
                                }
                            }
                        }
                        VStack(alignment: .leading, spacing: 24) {
                            sectionTitle("开始下厨", caption: "METHOD")
                            ForEach(Array(dish.steps.enumerated()), id: \.offset) { index, step in
                                HStack(alignment: .top, spacing: 18) {
                                    Text(String(format: "%02d", index + 1))
                                        .font(.system(.title2, design: .rounded).weight(.light))
                                        .foregroundStyle(.secondary).monospacedDigit()
                                    Text(step).font(.body).lineSpacing(6)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 28)
                    .padding(.bottom, 40)
                    .opacity(appearance.contentOpacity)
                }
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
            .ignoresSafeArea(edges: .top)
            .background(Color(.systemGroupedBackground))
            .overlay(alignment: .topLeading) {
                GlassEffectContainer {
                    Button(action: onClose) {
                        Image(systemName: "arrow.left").font(.body.weight(.semibold))
                            .frame(width: 46, height: 46)
                            .modifier(DishGlassButton())
                    }
                    .tint(.primary)
                    .accessibilityLabel("返回餐桌")
                    .accessibilityIdentifier("dish.close")
                }
                .padding(.leading, 20)
                .padding(.top, 8 + topInset)
                .opacity(appearance.contentOpacity)
            }
        }
        .accessibilityAction(.escape, onClose)
    }

    private var facts: some View {
        Group {
            fact("辣度", value: dish.spiceName, symbol: "flame")
            fact("制作时间", value: "\(dish.minutes) 分钟", symbol: "clock")
            fact("材料", value: "\(dish.ingredientLines.count) 种", symbol: "leaf")
        }
    }

    private func sectionTitle(_ title: String, caption: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(caption).font(.caption2.weight(.medium)).tracking(2).foregroundStyle(.secondary)
            Text(title).font(.title2.bold())
        }
    }

    private func fact(_ title: String, value: String, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: symbol).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.system(.headline, design: .rounded))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
