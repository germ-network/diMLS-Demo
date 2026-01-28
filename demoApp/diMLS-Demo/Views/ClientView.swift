//
//  ClientView.swift
//  diMLS-Demo
//
//  Created by Mark @ Germ on 1/22/26.
//

import SwiftUI

struct ClientView: View {
    let client: DemoClientGroup
    let bundle: Bundle

    var body: some View {
        VStack {
            Text("Sender: \(client.name)")
                .padding(5)

            if let group = client.group {
                GroupView(group: group, client: client, bundle: bundle)
            } else if bundle.clients.count == 1 {
                Button("Init DiGroup", action: initDiGroup)
            }
            Label("History", systemImage: "book")
            HStack {
                HistoryView(client: client)
                    .padding(.trailing)
                QueueView(client: client, bundle: bundle)
            }
            if let errorMessage = client.errorMessage {
                Text("Error: \(errorMessage)")
            }
        }
    }

    private func initDiGroup() {
        do {
            try bundle.initDiGroup()
        } catch {
            client.append(historyEntry: "Error init DiGroup \(error)")
        }
    }
}

//#Preview {
//    ClientView()
//}
