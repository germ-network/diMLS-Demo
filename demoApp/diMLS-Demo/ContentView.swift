//
//  ContentView.swift
//  diMLS-Demo
//
//  Created by Mark @ Germ on 12/14/25.
//

import SwiftData
import SwiftUI

struct ContentView: View {
    @State private var bundle = Bundle()

    var body: some View {
        TabView {
            Tab("Split View", systemImage: "list.bullet") {
                SplitView(bundle: bundle)
            }
            Tab("Wide View", systemImage: "map") {
                WideView(bundle: bundle)
            }
        }
    }
}

#Preview {
    ContentView()
}
