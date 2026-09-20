//
//  ContentView.swift
//  ios-learning
//
//  Created by 彭少林 on 2025/12/8.
//

import SwiftUI
import SwiftData

/// tab items
enum AppTab: AnimatedTabSelectionProtocol{
    case call
    case table
    case plaza
    case settings
    
    var symbolImage: String{
        switch self{
        case .call: return "phone.down.waves.left.and.right"
        case .table :return "fork.knife"
        case .plaza: return "square.grid.2x2"
        case .settings: return "gearshape.fill"
        }
    }
    
    var title: String{
        switch self{
        case .call: return "Call"
        case .table :return "餐桌"
        case .plaza: return "广场"
        case .settings: return "Settings"
        }
    }
}

struct ContentView: View {
    @State private var selectTab: AppTab = .call

    var body: some View {
        AnimatedTabView(selection: $selectTab){
            /// you can use the Native Tab just like normal Tabview
            Tab.init(AppTab.call.title, systemImage: AppTab.call.symbolImage, value: .call){
                Home()
            }
            
            Tab.init(AppTab.table.title, systemImage: AppTab.table.symbolImage, value: .table){
                DishTableView()
            }
            
            Tab.init(AppTab.plaza.title, systemImage: AppTab.plaza.symbolImage, value: .plaza){
                PlazaView()
            }
            
            Tab.init(AppTab.settings.title, systemImage: AppTab.settings.symbolImage, value: .settings){
                AppleDesignPlayground()
            }
        }effects: { tab in
            switch tab {
            case .call : [.bounce.up]
            case .table : []
            case .plaza : [.bounce.up]
            case .settings : [.rotate]
            }
        } customAnimation: { tab, imageView in
            if tab == .table { CutleryTabAnimation.play(on: imageView) }
        }
    }

}

#Preview {
    ContentView()
        .modelContainer(for: [Item.self, Dish.self], inMemory: true)
}
