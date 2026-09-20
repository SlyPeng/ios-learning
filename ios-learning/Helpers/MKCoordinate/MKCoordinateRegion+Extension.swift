//
//  MKCoordinateRegion+Extension.swift
//  ios-learning
//
//  Created by 彭少林 on 2025/12/11.
//

import SwiftUI
import MapKit


extension MKCoordinateRegion {
    
    /// Acts as user currentlocation
    static var applePark:Self {
        Self(
            center: CLLocationCoordinate2D(latitude: 37.3346, longitude: -122.0090),
            latitudinalMeters: 250000,
            longitudinalMeters: 250000
        )
    }

    /// 广场地图的近景：Apple Park 周边
    static var plaza: Self {
        Self(
            center: applePark.center,
            latitudinalMeters: 9000,
            longitudinalMeters: 9000
        )
    }
}
