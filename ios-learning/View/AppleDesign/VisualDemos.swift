import SwiftUI

struct MaterialsDemo: View {
    @Environment(\.designReduceTransparency) private var reduceTransparency
    @Environment(\.designReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var weight = 1
    @State private var alternate = false

    private var surface: AnyShapeStyle {
        if reduceTransparency || contrast == .increased {
            return AnyShapeStyle(Color(.secondarySystemGroupedBackground))
        }
        switch weight {
        case 0: return AnyShapeStyle(.ultraThinMaterial)
        case 1: return AnyShapeStyle(.regularMaterial)
        default: return AnyShapeStyle(.thickMaterial)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            ZStack {
                LinearGradient(colors: alternate ? [.indigo, .pink, .orange] : [.blue, .teal, .mint], startPoint: .topLeading, endPoint: .bottomTrailing)
                GeometryReader { geometry in
                    Circle()
                        .fill(.white.opacity(0.4))
                        .frame(width: 160, height: 160)
                        .offset(x: alternate ? geometry.size.width - 140 : -40, y: alternate ? 140 : -40)
                    RoundedRectangle(cornerRadius: 36)
                        .fill(.yellow.opacity(0.45))
                        .frame(width: 130, height: 190)
                        .rotationEffect(.degrees(30))
                        .offset(x: alternate ? 10 : geometry.size.width - 110, y: 150)
                }
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 12) {
                    Image(systemName: "square.3.layers.3d").font(.largeTitle)
                    Text("看见层次").font(.title2.bold())
                    Text("材质让内容分层，也让背景保持联系。")
                        .font(.body)
                        .fixedSize(horizontal: false, vertical: true)
                    Label(reduceTransparency ? "不透明材质" : "背景透过表面", systemImage: "circle.lefthalf.filled")
                        .font(.caption.weight(.semibold))
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(surface, in: .rect(cornerRadius: 24))
                .overlay {
                    RoundedRectangle(cornerRadius: 24)
                        .strokeBorder(contrast == .increased ? Color.primary : Color.white.opacity(0.4), lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.12), radius: 20, y: 10)
                .padding(24)
            }
            .frame(minHeight: 340)
            .clipShape(.rect(cornerRadius: 28))

            Picker("材质厚度", selection: $weight) {
                Text("轻薄").tag(0)
                Text("常规").tag(1)
                Text("厚实").tag(2)
            }
            .pickerStyle(.segmented)

            Button("切换背景", systemImage: "circle.lefthalf.filled") {
                withAnimation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 1)) {
                    alternate.toggle()
                }
            }
            .buttonStyle(.glass)
            .controlSize(.large)

            DemoNote(title: "材质不是一层灰色", text: "切换背景和厚度，观察颜色如何透过表面。开启「减少透明度」或系统增强对比度后，面板会使用实色，优先保证可读性。")
        }
    }
}

struct TypographyDemo: View {
    @Environment(\.dynamicTypeSize) private var systemSize
    @State private var preview = 0

    private var textSize: DynamicTypeSize {
        switch preview {
        case 1: .xxxLarge
        case 2: .accessibility2
        default: systemSize
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Picker("预览字号", selection: $preview) {
                Text("跟随系统").tag(0)
                Text("更大字号").tag(1)
                Text("辅助功能字号").tag(2)
            }
            .pickerStyle(.menu)
            .accessibilityIdentifier("typography.size")

            VStack(alignment: .leading, spacing: 20) {
                Text("DAILY NOTES")
                    .font(.caption.weight(.semibold))
                    .tracking(1.2)
                    .foregroundStyle(.pink)
                Text("把注意力，\n留给重要的事。")
                    .font(.largeTitle.bold())
                    .tracking(-0.5)
                Text("设计，是让阅读变得轻松。")
                    .font(.headline)
                Text("清晰的层次不只依赖字号。字重、行间距和留白一起建立节奏，让目光自然找到下一句话。")
                    .font(.body)
                    .lineSpacing(5)
                Divider()
                Label("系统字体 · 自适应排版", systemImage: "textformat.size")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 24))
            .dynamicTypeSize(textSize)

            DemoNote(title: "放大文字，不牺牲内容", text: "切换到辅助功能字号，卡片会随文字自然增高。默认尊重设备字号；深色模式和增强对比度也会使用系统配色。")
        }
    }
}
