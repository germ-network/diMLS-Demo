//
//  SenderGroupView.swift
//  diMLS-Demo
//
//  Created by Mark @ Germ on 1/24/26.
//

import SwiftUI

struct SenderGroupView: View {
    let senderGroup: SendGroup

    var body: some View {
        VStack {
            Text("Send group:")
            if let recipients = senderGroup.recipients {
                HStack {
                    ForEach(recipients) {
                        Text($0.name)
                    }
                }
            } else {
                Text("Send group not yet created")
            }
        }
    }
}

//#Preview {
//    SenderGroupView()
//}
