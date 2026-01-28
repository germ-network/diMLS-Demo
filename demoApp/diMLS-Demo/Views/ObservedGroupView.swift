//
//  ObservedGroupView.swift
//  diMLS-Demo
//
//  Created by Mark @ Germ on 1/23/26.
//

import SwiftUI

struct ObservedGroupView: View {
    let group: ObservedGroup

    var body: some View {
        VStack {
            Text("Observed group:")
            HStack {
                ForEach(group.members) {
                    Text($0.name)
                }
            }
        }
    }
}

//#Preview {
//    ObservedGroup()
//}
