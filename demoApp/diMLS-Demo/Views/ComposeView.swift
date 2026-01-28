//
//  ComposeView.swift
//  diMLS-Demo
//
//  Created by Mark @ Germ on 1/24/26.
//

import SwiftUI

struct ComposeView: View {
    let client: DemoClientGroup
    let group: DemoGroup
    let bundle: Bundle
    @State private var textField: String = ""

    var body: some View {
        HStack {
            TextField(text: $textField) {
                Text("Compose:")
            }
            Button("Send", action: send)
        }
    }

    func send() {
        let message = textField
        textField = ""
        do {
            try bundle
                .encryptAndSend(message: message, sender: client, group: group)
        } catch {
            print("error sending: \(error)")
            client.show(error: "error sending: \(error)")
        }
    }
}

//#Preview {
//    ComposeView()
//}
