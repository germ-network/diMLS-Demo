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
            HStack {
                ForEach(senderGroup.recipients ?? []) {
                    Text($0.name)
                }
            }
        }
    }
}

//#Preview {
//    SenderGroupView()
//}
