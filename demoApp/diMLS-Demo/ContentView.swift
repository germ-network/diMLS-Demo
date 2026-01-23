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
    @State private var errorMessage: String? = nil

    var body: some View {
        NavigationSplitView {
            List {
                ForEach(bundle.clients) { client in
                    NavigationLink {
                        ClientView(client: client, bundle: bundle)
                    } label: {
                        Text(client.name)
                    }
                }
            }
            #if os(macOS)
                .navigationSplitViewColumnWidth(min: 180, ideal: 200)
            #endif
            .toolbar {
                #if os(iOS)
                    ToolbarItem(placement: .navigationBarTrailing) {
                        EditButton()
                    }
                #endif
            }
        } detail: {
            Text("Select an item")
        }
    }
}

#Preview {
    ContentView()
}
