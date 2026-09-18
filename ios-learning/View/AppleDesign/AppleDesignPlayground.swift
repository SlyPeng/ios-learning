import SwiftUI

extension EnvironmentValues {
    @Entry var designReduceMotion = false
    @Entry var designReduceTransparency = false
}

enum DesignDemo: String, CaseIterable, Identifiable {
    case response, spring, momentum, materials, sheets, typography

    var id: String { rawValue }

    var title: String {
        switch self {
        case .response: "即时反馈"
        case .spring: "弹簧实验室"
        case .momentum: "惯性与吸附"
        case .materials: "材质与层次"
        case .sheets: "原生浮层"
        case .typography: "字体与可读性"
        }
    }

    var subtitle: String {
        switch self {
        case .response: "按下即回应，松手再确认。"
        case .spring: "改变响应与阻尼，连续点击改变方向。"
        case .momentum: "拖动、轻甩，或在回弹途中重新抓住。"
        case .materials: "透过材质看见背景，感受空间层次。"
        case .sheets: "在半屏与全屏之间自然切换。"
        case .typography: "用字号、字重与留白建立阅读顺序。"
        }
    }

    var symbol: String {
        switch self {
        case .response: "hand.tap"
        case .spring: "waveform.path"
        case .momentum: "move.3d"
        case .materials: "square.3.layers.3d"
        case .sheets: "rectangle.bottomhalf.inset.filled"
        case .typography: "textformat.size"
        }
    }

    var tint: Color {
        switch self {
        case .response: .blue
        case .spring: .orange
        case .momentum: .indigo
        case .materials: .teal
        case .sheets: .purple
        case .typography: .pink
        }
    }
}

struct AppleDesignPlayground: View {
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.accessibilityReduceTransparency) private var systemReduceTransparency
    @State private var reduceMotion = false
    @State private var reduceTransparency = false
    @State private var showOptions = false
    @Namespace private var navigation

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("INTERACTION LAB", systemImage: "sparkle")
                            .font(.caption.weight(.semibold))
                            .tracking(1.5)
                            .foregroundStyle(.blue)
                        Text("让界面，\n回应你的直觉。")
                            .font(.largeTitle.bold())
                            .tracking(-0.8)
                        Text("6 个可以亲手体验的设计实验。\n点击卡片，从一个细节开始。")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 8)

                    ForEach(DesignDemo.allCases) { demo in
                        NavigationLink(value: demo) {
                            HStack(alignment: .top, spacing: 16) {
                                Image(systemName: demo.symbol)
                                    .font(.title2)
                                    .foregroundStyle(demo.tint)
                                    .frame(width: 48, height: 48)
                                    .background(demo.tint.opacity(0.1), in: .rect(cornerRadius: 14))
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(demo.title).font(.headline)
                                    Text(demo.subtitle)
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                                    .padding(.top, 16)
                            }
                            .padding(20)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 24))
                        }
                        .buttonStyle(DesignPressStyle())
                        .accessibilityIdentifier("demo.\(demo.rawValue)")
                        .matchedTransitionSource(id: demo, in: navigation)
                    }

                    Text("使用系统字体与原生交互，适配深色模式、动态字体及辅助功能设置。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 4)
                }
                .padding(20)
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Apple Design")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("体验设置", systemImage: "slider.horizontal.3") { showOptions = true }
                }
            }
            .navigationDestination(for: DesignDemo.self) { demo in
                DemoDestination(demo: demo)
                    .navigationTransition(.zoom(sourceID: demo, in: navigation))
            }
            .sheet(isPresented: $showOptions) {
                NavigationStack {
                    Form {
                        Section {
                            Toggle("减少动态效果", isOn: $reduceMotion)
                            Toggle("减少透明度", isOn: $reduceTransparency)
                        } footer: {
                            Text("仅影响演示场。系统已开启的辅助功能会优先保留；系统导航和 Sheet 动效由 iOS 设置控制。")
                        }
                    }
                    .navigationTitle("体验设置")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("完成") { showOptions = false }
                        }
                    }
                }
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
        }
        .environment(\.designReduceMotion, systemReduceMotion || reduceMotion)
        .environment(\.designReduceTransparency, systemReduceTransparency || reduceTransparency)
    }
}

private struct DemoDestination: View {
    let demo: DesignDemo

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                Text(demo.subtitle)
                    .font(.title3)
                    .foregroundStyle(.secondary)
                Group {
                    switch demo {
                    case .response: ResponseDemo()
                    case .spring: SpringDemo()
                    case .momentum: MomentumDemo()
                    case .materials: MaterialsDemo()
                    case .sheets: SheetDemo()
                    case .typography: TypographyDemo()
                    }
                }
            }
            .padding(24)
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(demo.title)
        .navigationBarTitleDisplayMode(.inline)
        .tint(demo.tint)
    }
}

struct DesignPressStyle: ButtonStyle {
    @Environment(\.designReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.75 : 1)
            .animation(configuration.isPressed ? nil : .spring(response: 0.3, dampingFraction: 1), value: configuration.isPressed)
    }
}

struct DemoNote: View {
    let title: String
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            Text(text).font(.subheadline).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
    }
}

#Preview {
    AppleDesignPlayground()
}
