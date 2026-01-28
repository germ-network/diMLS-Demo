//
//  SplitView.swift
//  diMLS-Demo
//
//  Created by Mark @ Germ on 1/24/26.
//

import SwiftUI

struct SplitView: View {
    let bundle: Bundle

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
//                #if os(iOS)
//                    ToolbarItem(placement: .navigationBarTrailing) {
//                        EditButton()
//                    }
//                #endif
                Button("Reset") {
                    bundle.reset()
                }
            }
        } detail: {
            Text("Select a group member")
        }
    }
}

#Preview {
    SplitView(bundle: Bundle())
}
