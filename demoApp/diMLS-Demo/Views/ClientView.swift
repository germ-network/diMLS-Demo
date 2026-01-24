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
            ObservedGroupView(group: client.observedGroup)
                .padding(5)
            SenderGroupView(senderGroup: client.sendGroup)
                .padding(5)
            ComposeView(client: client, bundle: bundle)
                .padding(5)
            Button("Invite new member", action: inviteNew)
            Label("History", systemImage: "book")
            ScrollView {
                VStack(alignment: .leading) {
                    ForEach(client.history) {
                        Text($0.message)
                    }
                }
            }
        }
    }

    private func inviteNew() {
        do {
            try bundle.inviteNew(from: client)
        } catch {
            client.append(historyEntry: "Error inviting new member: \(error)")
        }
    }
}

//#Preview {
//    ClientView()
//}
