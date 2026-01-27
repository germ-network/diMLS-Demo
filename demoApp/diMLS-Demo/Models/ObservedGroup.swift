//
//  ObservedGroup.swift
//  diMLS-Demo
//
//  Created by Mark @ Germ on 1/23/26.
//

import DistributedMLS
import Foundation
import PrototypeDiMLS
import SwiftUI

@Observable final class ObservedGroup {
    var members: [Member]

    init(members: [Member]) {
        self.members = members
    }

    struct Member: Identifiable {
        let referenceId: Data
        let name: String
        var state: State

        var id: Data { referenceId }
        enum State: Equatable {
            case invited
            case known
            case joined
        }
    }
}

//to faclilitate soring
extension ObservedGroup.Member: Equatable, Comparable {
    static func < (lhs: ObservedGroup.Member, rhs: ObservedGroup.Member) -> Bool {
        lhs.referenceId.lexicographicallyPrecedes(rhs.referenceId)
    }
}

//awakwardly, need the whole bundle to update the names
extension Bundle {
    func observedGroup(group: DemoClient.Group) throws -> ObservedGroup {
        let members: [ObservedGroup.Member] = try group.totalGroup.members
            .map { (key, value) in
                let state: ObservedGroup.Member.State =
                    switch value {
                    case .claimed:
                        .joined
                    case .invited:
                        .invited
                    case .known:
                        .known
                    }
                return .init(
                    referenceId: key,
                    name: try name(referenceId: key),
                    state: state
                )

            }

        return .init(members: members.sorted())
    }
}
