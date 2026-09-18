import SwiftUI

struct ResponseDemo: View {
    @Environment(\.designReduceMotion) private var reduceMotion
    @State private var saved = false

    var body: some View {
        VStack(spacing: 28) {
            Image(systemName: saved ? "checkmark.circle.fill" : "bookmark.circle")
                .font(.system(size: 72, weight: .light))
                .foregroundStyle(saved ? .green : .blue)
                .contentTransition(.opacity)
                .accessibilityHidden(true)

            Button {
                withAnimation(.easeOut(duration: reduceMotion ? 0.1 : 0.2)) { saved.toggle() }
            } label: {
                Label(saved ? "已收藏 · 点击撤销" : "收藏这份灵感", systemImage: saved ? "checkmark" : "bookmark")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .foregroundStyle(.white)
                    .background(saved ? Color.green : Color.blue, in: .rect(cornerRadius: 18))
            }
            .buttonStyle(DesignPressStyle())
            .accessibilityIdentifier("response.save")
            .sensoryFeedback(.success, trigger: saved) { _, newValue in newValue }

            DemoNote(title: "试着按住，再移开", text: "按钮按下就回应，松手才提交。移出按钮后松手可以取消；收藏后再次点击即可撤销。真机还会在收藏成功时给出轻触反馈。")
        }
        .padding(.top, 28)
    }
}

struct SpringDemo: View {
    @Environment(\.designReduceMotion) private var reduceMotion
    @State private var response = 0.4
    @State private var damping = 1.0
    @State private var onRight = false

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(.orange.opacity(0.1)).frame(height: 8)
                    if reduceMotion {
                        HStack {
                            if onRight { Spacer() }
                            orb.transition(.opacity)
                            if !onRight { Spacer() }
                        }
                        .id(onRight)
                        .transition(.opacity)
                    } else {
                        orb.offset(x: onRight ? max(geometry.size.width - 64, 0) : 0)
                    }
                }
                .frame(height: 100)
            }
            .frame(height: 100)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("弹簧位置")
            .accessibilityValue(onRight ? "右侧" : "左侧")

            Button("改变方向", systemImage: "arrow.left.arrow.right") {
                withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .spring(response: response, dampingFraction: damping)) {
                    onRight.toggle()
                }
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .accessibilityIdentifier("spring.redirect")

            VStack(alignment: .leading, spacing: 16) {
                LabeledContent("响应") { Text("\(response, specifier: "%.2f") 秒") }
                Slider(value: $response, in: 0.2...0.8, step: 0.05) { Text("响应时间") }
                LabeledContent("阻尼") { Text("\(damping, specifier: "%.2f")") }
                Slider(value: $damping, in: 0.65...1, step: 0.05) { Text("阻尼") }
            }
            .monospacedDigit()

            DemoNote(title: "不必等它停下来", text: "连续点击「改变方向」，弹簧会从当前画面继续运动。响应越小越利落，阻尼越小回弹越明显；阻尼为 1 时平稳到位。")
        }
    }

    private var orb: some View {
        Image(systemName: "sparkle")
            .font(.title)
            .foregroundStyle(.white)
            .frame(width: 64, height: 64)
            .background(.orange.gradient, in: .circle)
            .shadow(color: .orange.opacity(0.2), radius: 12, y: 6)
    }
}

struct SheetDemo: View {
    @Environment(\.designReduceTransparency) private var reduceTransparency
    @State private var presented = false
    @State private var detent: PresentationDetent = .medium
    @State private var focus = true

    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "rectangle.bottomhalf.inset.filled")
                .font(.system(size: 80, weight: .ultraLight))
                .foregroundStyle(.purple)
                .padding(32)
                .accessibilityHidden(true)
            Button("打开浮层", systemImage: "arrow.up.to.line") {
                detent = .medium
                presented = true
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .accessibilityIdentifier("sheet.open")
            DemoNote(title: "交给熟悉的系统手势", text: "向上拖动展开，向下拖动收起或关闭。原生 Sheet 会接管惯性、边缘阻力和手势中断，让内容始终留在可预测的位置。")
        }
        .frame(maxWidth: .infinity)
        .sheet(isPresented: $presented) {
            NavigationStack {
                Form {
                    Section {
                        Label("留一点空间，给此刻。", systemImage: "moon.stars")
                            .font(.title3)
                        Toggle("专注模式演示", isOn: $focus)
                    } footer: {
                        Text("这是本地交互演示，不会更改设备的专注模式。")
                    }
                    Section("浮层高度") {
                        Button(detent == .large ? "收起到半屏" : "展开到全屏") {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                detent = detent == .large ? .medium : .large
                            }
                        }
                        .accessibilityIdentifier("sheet.resize")
                    }
                }
                .scrollContentBackground(.hidden)
                .navigationTitle("此刻")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("完成") { presented = false }
                            .accessibilityIdentifier("sheet.done")
                    }
                }
            }
            .presentationDetents([.medium, .large], selection: $detent)
            .presentationDragIndicator(.visible)
            .presentationBackground(reduceTransparency ? AnyShapeStyle(Color(.systemBackground)) : AnyShapeStyle(.regularMaterial))
        }
    }
}
