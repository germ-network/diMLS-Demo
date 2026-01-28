//
//  QueueView.swift
//  diMLS-Demo
//
//  Created by Mark @ Germ on 1/24/26.
//

import SwiftUI

struct QueueView: View {
    let client: DemoClientGroup
    let bundle: Bundle

    var body: some View {
        ScrollView {
            VStack(alignment: .leading) {
                Text("Queued messages")
                ForEach(client.queue) {
                    QueueRowView(row: $0, client: client, bundle: bundle)
                }
            }
        }
    }
}

struct QueueRowView: View {
    let row: DemoClientGroup.QueueEntry
    let client: DemoClientGroup
    let bundle: Bundle

    var body: some View {
        HStack {
            Text("ciphertext from \(row.sender)")
            Button("process", action: process)
        }
    }

    func process() {
        do {
            try client.process(message: row, bundle: bundle)
        } catch {
            client.show(error: "Error processing message: \(error)")
        }
    }
}

//#Preview {
//    QueueView()
//}
