//
//  CustomMapView.swift
//  ios-learning
//
//  Created by 彭少林 on 2025/12/11.
//

import MapKit
import SwiftUI

/// 广场里的地图界面。可以拖动、缩放，初始定位在 Apple Park。
struct CustomMapView: View {
    var region: MKCoordinateRegion = .plaza

    var body: some View {
        Map(initialPosition: .region(region)) { }
            .mapStyle(.standard(elevation: .flat))
    }
}

#Preview {
    CustomMapView()
}
