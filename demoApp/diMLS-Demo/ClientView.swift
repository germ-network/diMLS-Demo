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

    @State private var adding: Task<Void, Error>? = nil

    var body: some View {
        VStack {
            Text(client.name)
            Button("Invite new member", action: inviteNew)
        }
    }

    private func inviteNew() {
        guard adding == nil else {
            print("Already adding a new member")
            return
        }
        let newTask = Task<Void, Error> {
            try await bundle.inviteNew(from: client)
        }
        adding = newTask
        Task {
            do {
                try await newTask.value
            } catch {
                print("Error adding \(error)")
            }
            adding = nil
        }
    }
}

//#Preview {
//    ClientView()
//}
