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
            ObservedGroupView(group: client.observedGroup)
            SenderGroupView(senderGroup: client.sendGroup)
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
