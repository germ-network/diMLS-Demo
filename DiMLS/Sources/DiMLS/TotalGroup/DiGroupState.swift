//
//  TotalGroup.swift
//  DiMLS
//
//  Created by Mark @ Germ on 12/29/25.
//

import Foundation

//state of the observed group, including (permanently) removed members
public final class DiGroupState {
    ///we can join at any time, and don't need to reconstruct adds from the group membership
    public let diGroupId: Data
    private(set) var members: Set<DiMLS.ReferenceID>
    ///we do need to remember the removes, and send them to new joiners

    public var count: Int { members.count }

    public init(
        diGroupId: Data,
        members: Set<DiMLS.ReferenceID>,
    ) {
        self.diGroupId = diGroupId
        self.members = members
    }

    public convenience init(archive: Archive) {
        self.init(
            diGroupId: archive.diGroupId,
            members: archive.members,

        )
    }

    public func canAdd(_ member: DiMLS.ReferenceID) -> Bool {
        !members.contains(member)
    }


    public func added(member: DiMLS.ReferenceID) throws {
        guard canAdd(member) else {
            throw DiMLSError.disallowed
        }
        members.insert(member)
    }
}

extension DiMLS {
    enum Operation {
        //in this context, the creator added themselves implicitly
        case add(ReferenceID)
    }
}

extension DiGroupState: Archivable {
    public typealias Archive = Snapshot
    public struct Snapshot: Codable, Sendable {
        public let diGroupId: Data
        public let members: Set<DiMLS.ReferenceID>
        //array makes it easier to encode stably over the wire

        public init(
            diGroupId: Data,
            members: Set<DiMLS.ReferenceID>,
        ) {
            self.diGroupId = diGroupId
            self.members = members
        }
    }

    public var archive: Archive {
        .init(
            diGroupId: diGroupId,
            members: members,
        )
    }
}
