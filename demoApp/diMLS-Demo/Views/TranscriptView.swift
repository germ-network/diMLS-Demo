//
//  HistoryView.swift
//  diMLS-Demo
//
//  Created by Mark @ Germ on 1/24/26.
//

import SwiftUI

struct HistoryView: View {
    let client: DemoClientGroup
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading) {
                Text("Event history")
                ForEach(client.history) {
                    Text($0.message)
                }
            }
        }
    }
}

//#Preview {
//    TranscriptView()
//}
