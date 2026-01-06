//
//  TotalGroup.swift
//  DiMLS
//
//  Created by Mark @ Germ on 12/29/25.
//

import Foundation

//state of the observed group, including (permanently) removed members
public final class DiGroupContext {
    ///we can join at any time, and don't need to reconstruct adds from the group membership
    public let diGroupId: Data
    private(set) var members: Set<DiMLS.ReferenceID>
    ///we do need to remember the removes, and send them to new joiners
    private var removed: [DiMLS.ReferenceID: UInt64]

    public var count: Int { members.count }

    public init(
        diGroupId: Data,
        members: Set<DiMLS.ReferenceID>,
        removed: [DiMLS.ReferenceID: UInt64]
    ) {
        self.diGroupId = diGroupId
        self.members = members
        self.removed = removed
    }

    public convenience init(archive: Archive) {
        self.init(
            diGroupId: archive.diGroupId,
            members: archive.members,
            removed: .init(
                archive.removed.map { ($0.referenceId, $0.epoch) },
                uniquingKeysWith: { min($0, $1) }
            )

        )
    }

    public func canAdd(_ member: DiMLS.ReferenceID) -> Bool {
        !members.contains(member) && !removed.keys.contains(member)
    }

    public var removedArray: [Removed] {
        removed.map { (key, value) in
            .init(referenceId: key, epoch: value)
        }
    }

    public func added(member: DiMLS.ReferenceID) throws {
        guard canAdd(member) else {
            throw DiMLSError.disallowed
        }
        members.insert(member)
    }
}

extension DiGroupContext {
    public struct Removed: Sendable, Codable, Equatable {
        public let referenceId: Data
        public let epoch: UInt64

        public init(referenceId: Data, epoch: UInt64) {
            self.referenceId = referenceId
            self.epoch = epoch
        }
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

extension DiGroupContext: Archivable {
    public typealias Archive = Snapshot
    public struct Snapshot: Codable, Sendable {
        public let diGroupId: Data
        public let members: Set<DiMLS.ReferenceID>
        //array makes it easier to encode stably over the wire
        public let removed: [Removed]

        public init(
            diGroupId: Data,
            members: Set<DiMLS.ReferenceID>,
            removed: [Removed]
        ) {
            self.diGroupId = diGroupId
            self.members = members
            self.removed = removed
        }
    }

    public var archive: Archive {
        .init(
            diGroupId: diGroupId,
            members: members,
            removed: removed.map { (key, value) in
                .init(referenceId: key, epoch: value)
            }.sorted(by: <)
        )
    }
}

extension DiGroupContext.Removed {
    //lex sorting
    static func < (lhs: Self, rhs: Self) -> Bool {
        //could be an asserst
        guard lhs.referenceId.count == rhs.referenceId.count else {
            return lhs.referenceId.count < rhs.referenceId.count
        }
        return lhs.referenceId.lexicographicallyPrecedes(rhs.referenceId)
    }
}
