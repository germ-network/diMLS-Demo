//
//  ManagedGroupStore.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 10/27/25.
//

import Foundation

//A storage interface for groups that we can roll back
struct ManagedGroupStore {
    let keyPackages: ManagedKeyPackageStore
    let groupState: ManagedGroupStateStore
    let preSharedKey: ManagedPreSharedKeyStore

    init(archive: Archive) {
        keyPackages = .init(archive: archive.keyPackages)
        groupState = .init(archive: archive.groupState)
        preSharedKey = .init(archive: archive.preSharedKey)
    }

    var archive: Archive {
        .init(
            keyPackages: keyPackages.archive,
            groupState: groupState.archive(),
            preSharedKey: preSharedKey.archive()
        )
    }

    public func lazyArchive() -> Archive? {
        guard groupState.dirty || preSharedKey.dirty else {
            return nil
        }

        return archive
    }

    func clientConfig(
        identityProvider: IdentityProviderProtocol
    ) -> ClientConfigFfi {
        .init(
            clientKeypackageStorage: keyPackages,
            groupStateStorage: groupState,
            identityProviderStorage: identityProvider,
            preSharedKeyStorage: preSharedKey,
            useRatchetTreeExtension: true
        )
    }
}

extension ManagedGroupStore {
    public struct Archive: Codable, Sendable, Equatable {
        let keyPackages: ManagedKeyPackageStore.Archive
        let groupState: ManagedGroupStateStore.Archive
        let preSharedKey: ManagedPreSharedKeyStore.Archive
    }
}
