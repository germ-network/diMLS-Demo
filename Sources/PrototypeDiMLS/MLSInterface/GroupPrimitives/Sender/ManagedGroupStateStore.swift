//
//  ManagedGroupStateStore.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 10/27/25.
//

import Foundation
import os

//this is for a single group
class ManagedGroupStateStore {
    let groupId: MLSGroupId
    var dirty: Bool = false
    var storage: MLSGroupState
    var conditionalStorage: MLSGroupState?

    public init(archive: Archive) {
        self.groupId = archive.groupId
        self.storage = .init(archive: archive.groupState)
    }
}

extension ManagedGroupStateStore: GroupStateStorageProtocol {
    public func state(groupId: Data) throws -> Data? {
        guard groupId == self.groupId else {
            throw MLSWrapperError.incorrectGroupId
        }

        return (conditionalStorage ?? storage).groupState
    }

    public func epoch(groupId: Data, epochId: UInt64) throws -> Data? {
        guard groupId == self.groupId else {
            throw MLSWrapperError.incorrectGroupId
        }

        let epoch = (conditionalStorage ?? storage).epochs[epochId]

        return epoch?.data
    }

    public func write(
        groupId: Data,
        groupState: Data,
        epochInserts: [EpochRecordFfi],
        epochUpdates: [EpochRecordFfi]
    ) throws {
        guard groupId == self.groupId else {
            throw MLSWrapperError.incorrectGroupId
        }

        if var conditionalStorage {
            conditionalStorage.update(
                groupState: groupState,
                epochInserts: epochInserts,
                epochUpdates: epochUpdates
            )
            self.conditionalStorage = conditionalStorage
        } else {
            dirty = true
            storage.update(
                groupState: groupState,
                epochInserts: epochInserts,
                epochUpdates: epochUpdates
            )
        }
    }

    public func maxEpochId(groupId: Data) throws -> UInt64? {
        guard groupId == self.groupId else {
            throw MLSWrapperError.incorrectGroupId
        }
        return storage
            .epochs
            .keys
            .sorted(by: >)
            .first
    }
}

extension ManagedGroupStateStore {
    struct Archive: Codable, Equatable {
        let groupId: MLSGroupId
        let groupState: MLSGroupState.Archive
    }

    public func archive() -> Archive {
        dirty = false
        return .init(groupId: groupId, groupState: storage.archive)
    }
}

public class MLSGroupState: Codable {
    static let logger = Logger(
        subsystem: "com.germnetwork.GermDM",
        category: "MLSGroupState")
    var groupState: Data
    var epochs: [UInt64: EpochRecordFfi]

    init(
        groupState: Data,
        epochInserts: [EpochRecordFfi],
        epochUpdates: [EpochRecordFfi]
    ) {
        self.groupState = groupState
        self.epochs = Dictionary(epochInserts.map { ($0.id, $0) }) { first, _ in
            Self.logger.error("duplicate insert epoch records")
            return first
        }
        for update in epochUpdates {
            self.epochs[update.id] = update
        }
    }

    func update(
        groupState: Data,
        epochInserts: [EpochRecordFfi],
        epochUpdates: [EpochRecordFfi]
    ) {
        self.groupState = groupState
        for insert in epochInserts {
            if epochs[insert.id] != nil {
                Self.logger.error("Inserting record that already exists")
            }
            epochs[insert.id] = insert
        }
        for update in epochUpdates {
            self.epochs[update.id] = update
        }
    }
}

//sendable variant
extension MLSGroupState {
    public struct Archive: Sendable, Codable, Equatable {
        public let groupState: Data
        public let epochs: [UInt64: EpochRecordFfi.Archive]
    }

    convenience init(archive: Archive) {
        self.init(
            groupState: archive.groupState,
            epochInserts: archive.epochs.values.map {
                .init(archive: $0)
            },
            epochUpdates: []
        )
    }

    var archive: Archive {
        .init(
            groupState: groupState,
            epochs: epochs.mapValues { $0.archive }
        )
    }
}

extension EpochRecordFfi {
    public struct Archive: Sendable, Codable, Equatable {
        public let id: UInt64
        public let data: Data
    }

    init(archive: Archive) {
        self.init(id: archive.id, data: archive.data)
    }

    var archive: Archive {
        .init(id: id, data: data)
    }
}
