//
//  ManagedClientStore.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 11/26/25.
//

import Foundation

//client intended for use with a single group
public struct ManagedClientStore {
    let keyPackages: ManagedKeyPackageStore
    let groupStore: ManagedClientGroupStateStore
    let preSharedKey: ManagedPreSharedKeyStore

    init() {
        self.init(archive: .init(), groupArchive: nil)
    }

    init(privateKeypackages: PrivateKeyPackageArchive) {
        keyPackages = .init(archive: privateKeypackages)
        groupStore = .init(archive: nil)
        preSharedKey = .init()
    }

    init(archive: Archive, groupArchive: ManagedGroupStateStore.Archive?) {
        keyPackages = .init(archive: archive.keyPackages)
        groupStore = .init(archive: groupArchive)
        preSharedKey = .init(archive: archive.preSharedKey)
    }

    func groupArchive() throws -> ManagedGroupStore.Archive {
        .init(
            keyPackages: keyPackages.archive,
            groupState: try groupStore.groupArchive(),
            preSharedKey: preSharedKey.archive()
        )
    }
}

extension ManagedClientStore {
    public struct Archive: Codable {
        let keyPackages: ManagedKeyPackageStore.Archive
        let preSharedKey: ManagedPreSharedKeyStore.Archive

        init() {
            self.keyPackages = .init()
            self.preSharedKey = .init()
        }

        init(
            keyPackages: ManagedKeyPackageStore.Archive,
            preSharedKey: ManagedPreSharedKeyStore.Archive
        ) {
            self.keyPackages = keyPackages
            self.preSharedKey = preSharedKey
        }
    }

    public var archive: Archive {
        .init(
            keyPackages: keyPackages.archive,
            preSharedKey: preSharedKey.archive()
        )
    }
}

typealias PrivateKeyPackageArchive = [Data: KeyPackageDataFfi]

//variant of ManagedGroupStateStore that can accept a single group creation
class ManagedClientGroupStateStore {
    var groupId: MLSGroupId?
    var storage: MLSGroupState?

    init(archive: ManagedGroupStateStore.Archive?) {
        groupId = archive?.groupId
        if let archive {
            storage = .init(archive: archive.groupState)
        } else {
            storage = nil
        }
    }
}

extension ManagedClientGroupStateStore: GroupStateStorageProtocol {
    public func state(groupId: Data) throws -> Data? {
        guard let storage else {
            throw MLSWrapperError.storageMissing
        }
        guard groupId == self.groupId else {
            throw MLSWrapperError.incorrectGroupId
        }

        return storage.groupState
    }

    public func epoch(groupId: Data, epochId: UInt64) throws -> Data? {
        guard let storage else {
            throw MLSWrapperError.storageMissing
        }
        guard groupId == self.groupId else {
            throw MLSWrapperError.incorrectGroupId
        }

        let epoch = storage.epochs[epochId]

        return epoch?.data
    }

    public func write(
        groupId: Data,
        groupState: Data,
        epochInserts: [EpochRecordFfi],
        epochUpdates: [EpochRecordFfi]
    ) throws {
        print("writing to managed client")
        //first writer wins
        if self.groupId == nil {
            self.groupId = groupId
            self.storage = .init(
                groupState: groupState,
                epochInserts: [],
                epochUpdates: []
            )
        } else {
            guard groupId == self.groupId else {
                throw MLSWrapperError.incorrectGroupId
            }
        }
        storage?.update(
            groupState: groupState,
            epochInserts: epochInserts,
            epochUpdates: epochUpdates
        )
    }

    public func maxEpochId(groupId: Data) throws -> UInt64? {
        //apparently this call is used by mls-rs to determine
        //if the group is already stored
        if self.groupId == nil {
            return nil
        }

        return storage?
            .epochs
            .keys
            .sorted(by: >)
            .first
    }
}

extension ManagedClientGroupStateStore {
    func groupArchive() throws -> ManagedGroupStateStore.Archive {
        guard let groupId, let storage else {
            throw MLSWrapperError.groupStateMissing
        }
        return .init(groupId: groupId, groupState: storage.archive)
    }
}
