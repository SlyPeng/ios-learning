//
//  Home.swift
//  ios-learning
//
//  Created by 彭少林 on 2025/12/9.
//

import SwiftUI

struct Home: View {
    /// View Properties
    @State private var allProfiles:[Profile] = profiles
    /// Detail Properties
    @State private var selectedProfile: Profile?
    @State private var showDetail: Bool = false
    @State private var heroProgress: CGFloat = 0
    @State private var showHeroView: Bool = true
    @State private var dragProgress: CGFloat = 0

    
    var body: some View {
        
        NavigationStack{
            List(allProfiles){ profile in
                HStack(spacing: 12){
                    Image(profile.profilePicture)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width:50,height:50)
                        .clipShape(.circle)
                        .opacity(selectedProfile?.id == profile.id ? 0 : 1)
                        .anchorPreference(key: AnchorKey.self, value: .bounds, transform: {
                            anchor in
                            return [profile.id.uuidString: anchor]
                        })
                    ProfileText(profile: profile)
                        .opacity(selectedProfile?.id == profile.id ? 0 : 1)
                        .anchorPreference(key: AnchorKey.self, value: .bounds) { anchor in
                            [profile.id.uuidString + "_TEXT": anchor]
                        }
                }
                .transformAnchorPreference(key: AnchorKey.self, value: .bounds) { value, anchor in
                    value[profile.id.uuidString + "_ROW"] = anchor
                }
                .contentShape(.rect)
                .onTapGesture {
                    selectedProfile = profile
                    showDetail = true
                    
                    withAnimation(.timingCurve(0.2, 1.3, 0.35, 1, duration: 0.48), completionCriteria: .removed){
                        heroProgress = 1.0
                    } completion:{
                        showHeroView = false
                    }
                }
            }
            .navigationTitle("progress Effect")
        }
        .blur(radius: 12 * heroProgress * (1 - dragProgress))
        .allowsHitTesting(!showDetail)
        .overlay{
            DetailView(
               selectedProfile: $selectedProfile,
               showDetail: $showDetail,
               heroProgress: $heroProgress,
               showHeroView: $showHeroView,
               dragProgress: $dragProgress
            )
        }
        /// Hero Animation Layer
        .overlayPreferenceValue(AnchorKey.self, {value in
            GeometryReader{ geomotry in
                /// Let's Check Whether We Have Both Source and Destination Frames
                if let selectedProfile,
                   let source = value[selectedProfile.id.uuidString],
                   let destination  = value["DESTINATION"]{
                    let sourceRect = geomotry[source]
                    let radius = sourceRect.height / 2
                    let destinationRect = geomotry[destination]
                    
                    let diffSize = CGSize(
                        width: destinationRect.width - sourceRect.width,
                        height: destinationRect.height - sourceRect.width
                    )
                    let diffOrigin = CGPoint(
                        x: destinationRect.minX - sourceRect.minX,
                        y: destinationRect.minY - sourceRect.minY
                    )

                    // Use the same page-to-row geometry in both directions.
                    if let row = value[selectedProfile.id.uuidString + "_ROW"],
                       let page = value["DETAIL_PAGE"] {
                        let rowRect = geomotry[row]
                        let pageRect = geomotry[page]
                        RoundedRectangle(cornerRadius: 12 * (1 - heroProgress))
                            .fill(.white)
                            .frame(
                                width: rowRect.width + (pageRect.width - rowRect.width) * heroProgress,
                                height: rowRect.height + (pageRect.height - rowRect.height) * heroProgress
                            )
                            .offset(
                                x: rowRect.minX + (pageRect.minX - rowRect.minX) * heroProgress,
                                y: rowRect.minY + (pageRect.minY - rowRect.minY) * heroProgress
                            )
                            .opacity(showHeroView ? 1 : 0)
                    }
                    
                    /// YOUR HERO VIEW
                    Image(selectedProfile.profilePicture)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(
                            width: sourceRect.width + (diffSize.width * heroProgress),
                            height: sourceRect.height + (diffSize.height * heroProgress)
                        )
                    
                        .clipShape(.rect(cornerRadius: radius + (25 * (1 - dragProgress * 0.25) - radius) * heroProgress))
                        .offset(
                            x: sourceRect.minX + (diffOrigin.x * heroProgress),
                            y: sourceRect.minY + (diffOrigin.y * heroProgress)
                        )
                        .opacity(showHeroView ? 1: 0)

                    if let textSource = value[selectedProfile.id.uuidString + "_TEXT"],
                       let textDestination = value["DETAIL_TEXT"] {
                        let start = geomotry[textSource]
                        let end = geomotry[textDestination]
                        let textScale = 1 + (end.width / max(start.width, 1) - 1) * heroProgress

                        ProfileText(profile: selectedProfile)
                            .scaleEffect(textScale, anchor: .topLeading)
                            .offset(
                                x: start.minX + (end.minX - start.minX) * heroProgress,
                                y: start.minY + (end.minY - start.minY) * heroProgress
                            )
                            .opacity(showHeroView ? 1 : 0)
                    }
                }
                   
                
            }
            .allowsHitTesting(false)
            
        })
    }
}


/// Detail View
struct DetailView: View{
    @Binding var selectedProfile: Profile?
    @Binding var showDetail: Bool
    @Binding var heroProgress: CGFloat
    @Binding var showHeroView: Bool
    @Binding var dragProgress: CGFloat
    /// Color Scheme Based Background Color
    @Environment(\.colorScheme) private var scheme
    @GestureState private var isDragging: Bool = false
    @State private var offset: CGSize = .zero
    @State private var isDismissing: Bool = false
    @State private var dragAnchor: UnitPoint = .center
    var body: some View{
        if let selectedProfile, showDetail {
            GeometryReader{ geometry in
                let size = geometry.size
                let safeArea = geometry.safeAreaInsets
                let pageHeight = size.height + safeArea.top + safeArea.bottom
                
                VStack(spacing: 0){
                    /// Detail Profile Image View
                    Rectangle()
                        .fill(.clear)
                        .overlay{
                            if !showHeroView{
                                Image(selectedProfile.profilePicture)
                                    .resizable()
                                    .aspectRatio(contentMode: .fill)
                                    .frame(width: size.width, height:400)
                                    .clipShape(.rect(cornerRadius: 25))
                                    .clipped()
                                    .transition(.identity)
                            }
                                
                        }
                        .frame(height:400)
                        
                        .clipped()
                        .anchorPreference(key: AnchorKey.self, value: .bounds, transform: {
                            anchor in
                            return ["DESTINATION": anchor]
                        })
                    ProfileText(profile: selectedProfile)
                        .anchorPreference(key: AnchorKey.self, value: .bounds) { anchor in
                            ["DETAIL_TEXT": anchor]
                        }
                        .padding(24)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Spacer(minLength: 0)
                }
                .frame(width: size.width, height: pageHeight)
                .background{
                    Rectangle()
                        .fill(.white)
                }
                /// close Button
                .overlay(alignment: .topLeading){
                    Button(action: {
                        dismissDetail()
                    }, label: {
                        Image(systemName: "xmark.circle")
                            .font(.largeTitle)
                            .imageScale(.medium)
                            .containerShape(.rect)
                            
                    })
                    .buttonStyle(.glass)
                    .padding()
                    .padding(.top, safeArea.top)
                    .opacity(showHeroView ? 0 : 1)
                    .animation(.snappy(duration: 0.2, extraBounce: 0), value: showHeroView)
                    
                }
                .transformAnchorPreference(key: AnchorKey.self, value: .bounds) { value, anchor in
                    value["DETAIL_PAGE"] = anchor
                }
                .opacity(showHeroView ? 0 : 1)
                // Scale around the initial touch so that point stays under the finger.
                .scaleEffect(1 - dragProgress * 0.25, anchor: dragAnchor)
                .offset(
                    x: offset.width,
                    y: offset.height - safeArea.top
                )
                .overlay(alignment: .leading){
                    Rectangle()
                        .fill(.clear)
                        .frame(width: 10)
                        .contentShape(.rect)
                        .allowsHitTesting(!showHeroView && !isDismissing)
                        .gesture(DragGesture(coordinateSpace: .global)
                            .updating($isDragging, body: {
                                _, out,_ in out = true
                            })
                            .onChanged({ value in
                                // Track both axes directly in screen coordinates, without animation.
                                var transaction = Transaction()
                                transaction.disablesAnimations = true
                                withTransaction(transaction) {
                                    if offset == .zero {
                                        let frame = geometry.frame(in: .global)
                                        dragAnchor = UnitPoint(
                                            x: min(max((value.startLocation.x - frame.minX) / max(size.width, 1), 0), 1),
                                            y: min(max((value.startLocation.y - frame.minY + safeArea.top) / max(pageHeight, 1), 0), 1)
                                        )
                                    }
                                    offset = CGSize(
                                        width: max(value.translation.width, 0),
                                        height: value.translation.height
                                    )
                                    dragProgress = min(hypot(offset.width, offset.height) / max(size.width * 0.6, 1), 1)
                                }
                            })
                            .onEnded({ value in
                                let translation = max(value.translation.width, 0)
                                let passedDistance = translation > size.width * 0.3
                                let passedVelocity = translation > 10 && value.velocity.width > 700
                                if passedDistance || passedVelocity {
                                    dismissDetail()
                                } else {
                                    withAnimation(.snappy(duration: 0.35, extraBounce: 0)) {
                                        offset = .zero
                                        dragProgress = .zero
                                    }
                                }
                            })
                        )
                }
                .onChange(of: isDragging) { _, dragging in
                    if !dragging && !isDismissing {
                        withAnimation(.snappy(duration: 0.35, extraBounce: 0)) {
                            offset = .zero
                            dragProgress = .zero
                        }
                    }
                }
                
            }
        }
        
    }

    private func dismissDetail() {
        guard !showHeroView && !isDismissing else { return }
        // Keep the destination anchor at the release position during the hero animation.
        isDismissing = true
        showHeroView = true
        withAnimation(.timingCurve(0.32, 0, 0.15, 1.16, duration: 0.32), completionCriteria: .removed) {
            heroProgress = .zero
        } completion: {
            showDetail = false
            selectedProfile = nil
            offset = .zero
            dragProgress = .zero
            isDismissing = false
        }
    }

}

private struct ProfileText: View {
    let profile: Profile

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(profile.userNmae)
                .fontWeight(.semibold)
            Text(profile.lastMsg)
                .font(.caption2)
                .foregroundStyle(.gray)
        }
        .fixedSize()
    }
}

#Preview {
    ContentView()
}
