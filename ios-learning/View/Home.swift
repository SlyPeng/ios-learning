import SwiftUI

struct Home: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var selectedProfile: Profile?
    @State private var transition = CallTransition()

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(profiles) { profile in
                        Button {
                            selectedProfile = profile
                            transition.open(reduceMotion: reduceMotion)
                        } label: {
                            HStack(spacing: 14) {
                                Image(profile.profilePicture)
                                    .resizable()
                                    .aspectRatio(contentMode: .fill)
                                    .frame(width: 56, height: 56)
                                    .clipShape(.circle)
                                    .anchorPreference(key: AnchorKey.self, value: .bounds) { [profile.id.uuidString: $0] }
                                CallProfileText(profile: profile)
                                    .anchorPreference(key: AnchorKey.self, value: .bounds) { [profile.id.uuidString + "_TEXT": $0] }
                                Spacer(minLength: 8)
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                            }
                            .opacity(selectedProfile?.id == profile.id ? 0 : 1)
                            .padding(16)
                            .contentShape(.rect)
                            .transformAnchorPreference(key: AnchorKey.self, value: .bounds) { $0[profile.id.uuidString + "_ROW"] = $1 }
                        }
                        .buttonStyle(CallPressStyle())
                        .listRowInsets(EdgeInsets())
                        .accessibilityIdentifier("call.profile.\(profile.userNmae)")
                    }
                } header: {
                    Text("最近联系")
                } footer: {
                    Text("点击联系人，展开最近的消息。")
                }
            }
            .navigationTitle("Call")
            .scrollDisabled(transition.isVisible)
        }
        .blur(radius: reduceTransparency ? 0 : 8 * backdropProgress)
        .allowsHitTesting(!transition.isVisible)
        .accessibilityHidden(transition.isVisible)
        .overlay {
            if let selectedProfile {
                CallDetailTargets(profile: selectedProfile)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .overlayPreferenceValue(AnchorKey.self) { anchors in
            GeometryReader { geometry in
                if let profile = selectedProfile, transition.isVisible,
                   let row = anchors[profile.id.uuidString + "_ROW"],
                   let image = anchors[profile.id.uuidString],
                   let text = anchors[profile.id.uuidString + "_TEXT"],
                   let page = anchors["CALL_PAGE"],
                   let destinationImage = anchors["CALL_IMAGE"],
                   let destinationText = anchors["CALL_TEXT"] {
                    Color.black.opacity(0.07 * backdropProgress)
                        .ignoresSafeArea()
                        .onTapGesture { transition.dismiss() }
                        .accessibilityHidden(true)
                    CallCard(
                        profile: profile,
                        transition: transition,
                        sourcePage: geometry[row],
                        sourceImage: geometry[image],
                        sourceText: geometry[text],
                        destinationPage: geometry[page],
                        destinationImage: geometry[destinationImage],
                        destinationText: geometry[destinationText],
                        safeArea: geometry.safeAreaInsets,
                        globalOrigin: geometry.frame(in: .global).origin
                    )
                    .opacity(transition.fade)
                }
            }
        }
        .onChange(of: transition.isVisible) { _, visible in
            if !visible { selectedProfile = nil }
        }
        .onDisappear {
            transition.finishWhenHidden()
            selectedProfile = nil
        }
    }

    private var backdropProgress: CGFloat {
        guard transition.isVisible else { return 0 }
        return min(max(transition.pose.progress, 0), 1) * max(0, 1 - (1 - transition.pose.scale) / 0.26) * transition.fade
    }
}

private struct CallDetailTargets: View {
    let profile: Profile

    var body: some View {
        GeometryReader { geometry in
            let safe = geometry.safeAreaInsets
            VStack(alignment: .leading, spacing: 24) {
                Color.clear.frame(height: safe.top + 44)
                Color.clear
                    .frame(height: min(geometry.size.height * 0.5, 400))
                    .anchorPreference(key: AnchorKey.self, value: .bounds) { ["CALL_IMAGE": $0] }
                    .padding(.horizontal, 20)
                CallProfileText(profile: profile)
                    .anchorPreference(key: AnchorKey.self, value: .bounds) { ["CALL_TEXT": $0] }
                    .scaleEffect(1.25, anchor: .topLeading)
                    .padding(.horizontal, 24)
                Spacer(minLength: 0)
            }
            .frame(width: geometry.size.width, height: geometry.size.height + safe.top + safe.bottom, alignment: .topLeading)
            .transformAnchorPreference(key: AnchorKey.self, value: .bounds) { $0["CALL_PAGE"] = $1 }
            .offset(y: -safe.top)
            .opacity(0)
        }
    }
}

private struct CallCard: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @GestureState private var gestureActive = false
    @State private var acceptsReturnGesture: Bool?
    let profile: Profile
    let transition: CallTransition
    let sourcePage: CGRect
    let sourceImage: CGRect
    let sourceText: CGRect
    let destinationPage: CGRect
    let destinationImage: CGRect
    let destinationText: CGRect
    let safeArea: EdgeInsets
    let globalOrigin: CGPoint

    private var progress: CGFloat { transition.pose.progress }
    private var basePage: CGRect { interpolate(sourcePage, destinationPage) }
    private var page: CGRect { transform(basePage) }
    private var image: CGRect { transform(interpolate(sourceImage, destinationImage)) }
    private var text: CGRect { transform(interpolate(sourceText, destinationText)) }
    private var chromeOpacity: CGFloat { min(max((progress - 0.55) / 0.45, 0), 1) }

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: cornerRadius)
                .fill(Color(.secondarySystemGroupedBackground))

            Image(profile.profilePicture)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: image.width, height: image.height)
                .clipShape(.rect(cornerRadius: max(0, (28 + (24 - 28) * progress) * transition.pose.scale)))
                .offset(x: image.minX - page.minX, y: image.minY - page.minY)
                .accessibilityHidden(true)

            CallProfileText(profile: profile)
                .frame(width: sourceText.width, height: sourceText.height, alignment: .topLeading)
                .scaleEffect(text.height / max(sourceText.height, 1), anchor: .topLeading)
                .offset(x: text.minX - page.minX, y: text.minY - page.minY)

            HStack {
                Button { transition.dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.body.weight(.semibold))
                        .frame(width: 44, height: 44)
                        .background(
                            reduceTransparency ? AnyShapeStyle(Color(.secondarySystemBackground)) : AnyShapeStyle(.regularMaterial),
                            in: .circle
                        )
                }
                .buttonStyle(CallPressStyle())
                .accessibilityLabel("关闭联系人")
                .accessibilityIdentifier("call.close")
                Spacer()
                Text("联系人").font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                Spacer()
                Color.clear.frame(width: 44, height: 44)
            }
            .frame(width: max(destinationPage.width - 40, 1))
            .scaleEffect(transition.pose.scale, anchor: .topLeading)
            .offset(x: 20 * transition.pose.scale, y: (safeArea.top + 8) * transition.pose.scale)
            .opacity(chromeOpacity)

            Text("向右轻扫，回到联系人")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(width: page.width)
                .offset(y: max(page.height - (safeArea.bottom + 48) * transition.pose.scale, 0))
                .opacity(chromeOpacity)
        }
        .frame(width: page.width, height: page.height, alignment: .topLeading)
        .clipShape(.rect(cornerRadius: cornerRadius))
        .shadow(color: .black.opacity(0.1 * chromeOpacity), radius: 20, y: 8)
        .contentShape(.rect)
        .simultaneousGesture(
            DragGesture(minimumDistance: 8, coordinateSpace: .global)
                .updating($gestureActive) { _, active, _ in active = true }
                .onChanged { value in
                    if acceptsReturnGesture == nil {
                        acceptsReturnGesture = CallGestureDecision.canBeginReturn(
                            startX: value.startLocation.x,
                            leftEdge: destinationPage.minX + globalOrigin.x,
                            translation: value.translation
                        )
                    }
                    guard acceptsReturnGesture == true else { return }
                    if !transition.isDragging {
                        transition.beginDrag(
                            at: value.startLocation,
                            page: page.offsetBy(dx: globalOrigin.x, dy: globalOrigin.y),
                            width: destinationPage.width
                        )
                    }
                    transition.drag(by: value.translation)
                }
                .onEnded { value in
                    if acceptsReturnGesture == true { transition.endDrag(velocity: value.velocity) }
                    acceptsReturnGesture = nil
                }
        )
        .onChange(of: gestureActive) { _, active in
            if !active {
                transition.cancelDrag()
                acceptsReturnGesture = nil
            }
        }
        .offset(x: page.minX, y: page.minY)
        .accessibilityAction(.escape) { transition.dismiss() }
    }

    private var cornerRadius: CGFloat { max(0, (12 + 16 * progress) * transition.pose.scale) }

    private func interpolate(_ start: CGRect, _ end: CGRect) -> CGRect {
        CGRect(
            x: start.minX + (end.minX - start.minX) * progress,
            y: start.minY + (end.minY - start.minY) * progress,
            width: max(1, start.width + (end.width - start.width) * progress),
            height: max(1, start.height + (end.height - start.height) * progress)
        )
    }

    private func transform(_ rect: CGRect) -> CGRect {
        let scale = transition.pose.scale
        return CGRect(
            x: basePage.midX + (rect.minX - basePage.midX) * scale + transition.pose.offset.width,
            y: basePage.midY + (rect.minY - basePage.midY) * scale + transition.pose.offset.height,
            width: rect.width * scale,
            height: rect.height * scale
        )
    }
}

private struct CallProfileText: View {
    let profile: Profile

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(profile.userNmae).font(.headline)
            Text(profile.lastMsg).font(.subheadline).foregroundStyle(.secondary)
        }
        .fixedSize()
        .foregroundStyle(.primary)
    }
}

private struct CallPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.7 : 1)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
    }
}

#Preview { ContentView() }
