//
//  WideView.swift
//  diMLS-Demo
//
//  Created by Mark @ Germ on 1/24/26.
//

import SwiftUI

struct WideView: View {
    let bundle: Bundle

    var body: some View {
        ScrollView(.horizontal) {
            HStack {
                ForEach(bundle.clients) { client in
                    ClientView(client: client, bundle: bundle)
                        .padding()
                }
            }
        }
    }
}

#Preview {
    WideView(bundle: Bundle())
}
