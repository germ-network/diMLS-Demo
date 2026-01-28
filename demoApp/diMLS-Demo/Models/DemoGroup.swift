//
//  DemoGroup.swift
//  diMLS-Demo
//
//  Created by Mark @ Germ on 1/27/26.
//

import PrototypeDiMLS
import SwiftUI

@Observable
final class DemoGroup {
    let group: DemoClient.Group

    //transparency about internal state
    //can't make the external objects @Observable, so we copy the values out
    var observedGroup: ObservedGroup
    var sendGroup: SendGroup

    init(group: DemoClient.Group) {
        self.group = group
        self.observedGroup = .init(members: [])
        self.sendGroup = .init(recipients: nil)
    }
}
