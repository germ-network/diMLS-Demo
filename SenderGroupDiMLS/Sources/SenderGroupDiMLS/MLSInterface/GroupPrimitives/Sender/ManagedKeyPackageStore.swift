//
//  ManagedKeyPackageStore.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 10/27/25.
//

import Foundation
import os

final class ManagedKeyPackageStore {
    static let logger = Logger(
        subsystem: "LocalMLSSwiftDataTests",
        category: "ManagedKeyPackageStore")

    typealias Archive = [Data: KeyPackageDataFfi]

    var storage: [Data: KeyPackageDataFfi]

    //capture generated kpkg id's
    private var noticing: Bool = false
    var noticed: Set<Data> = .init()

    init(archive: [Data: KeyPackageDataFfi] = [:]) {
        self.storage = archive
    }

    var archive: Archive {
        storage
    }
}

extension ManagedKeyPackageStore {
    //divert
    func startDivert() {
        assert(!noticing)
        noticed = []
        noticing = true
    }

    func stopDivert() -> Set<Data> {
        assert(noticing)
        noticing = false
        let result = noticed
        noticed = []
        return result
    }
}

extension ManagedKeyPackageStore: KeyPackageStorageProtocol {
    func delete(id: Data) throws {
        if storage[id] != nil {
            storage[id] = nil
        } else {
            Self.logger.error("deleting missing value")
        }
    }

    func insert(id: Data, pkg: KeyPackageDataFfi) throws {
        if noticing {
            noticed.insert(id)
        }
        storage[id] = pkg
    }

    func get(id: Data) throws -> KeyPackageDataFfi? {
        storage[id]
    }

}
