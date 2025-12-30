//
//  TotalGroup.swift
//  DiMLS
//
//  Created by Mark @ Germ on 12/29/25.
//

import Foundation

//state of the observed group, including (permanently) removed members
public final class TotalGroup {
    ///we can join at any time, and don't need to reconstruct adds from the group membership
    private var knownGroup: Set<DiMLS.ReferenceID>
    ///we do need to remember the removes, and send them to new joiners
    private var removed: [DiMLS.ReferenceID: UInt64]

    public var count: Int { knownGroup.count }

    public init(
        knownGroup: Set<DiMLS.ReferenceID>,
        removed: [DiMLS.ReferenceID: UInt64]
    ) {
        self.knownGroup = knownGroup
        self.removed = removed
    }

    public convenience init(archive: Archive) {
        self.init(knownGroup: archive.knownGroup, removed: archive.removed)
    }

    public func canAdd(_ member: DiMLS.ReferenceID) -> Bool {
        !knownGroup.contains(member) && !removed.keys.contains(member)
    }
}

extension DiMLS {
    enum Operation {
        //in this context, the creator added themselves implicitly
        case add(ReferenceID)
        //invaliates their adds after this epoch
        case removed(Removal)
    }

    struct Removal {
        let removed: ReferenceID
        //invaliates their actions after this epoch
        let theirEpoch: UInt64
    }
}

extension TotalGroup: Archivable {
    public struct Archive: Codable, Sendable {
        let knownGroup: Set<DiMLS.ReferenceID>
        let removed: [DiMLS.ReferenceID: UInt64]
    }

    public var archive: Archive {
        .init(knownGroup: knownGroup, removed: removed)
    }
}
