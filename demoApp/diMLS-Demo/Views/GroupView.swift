//
//  GroupView.swift
//  diMLS-Demo
//
//  Created by Mark @ Germ on 1/27/26.
//

import PrototypeDiMLS
import SwiftUI

struct GroupView: View {
    let group: DemoGroup
    let client: DemoClientGroup
    let bundle: Bundle

    var body: some View {
        VStack {
            ObservedGroupView(group: group.observedGroup)
                .padding(5)
            SenderGroupView(senderGroup: group.sendGroup)
                .padding(5)
            ComposeView(
                client: client,
                group: group,
                bundle: bundle
            )
            .padding(5)
            Button("Invite new member", action: inviteNew)

        }
    }

    private func inviteNew() {
        do {
            try bundle.inviteNew(from: client, group: group)
        } catch {
            client.append(historyEntry: "Error inviting new member: \(error)")
        }
    }
}

//#Preview {
//    GroupView()
//}
