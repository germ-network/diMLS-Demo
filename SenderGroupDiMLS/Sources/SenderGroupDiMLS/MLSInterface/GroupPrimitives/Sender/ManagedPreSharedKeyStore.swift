//
//  ManagedPreSharedKeyStore.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 10/27/25.
//

import Foundation
import os

class ManagedPreSharedKeyStore {
    var dirty: Bool = false
    var storage = [Data: Data]()

    init(archive: Archive = .init()) {
        storage = archive.storage
    }

    func insert(keyId: Data, key: Data) throws {
        guard storage[keyId] == nil else {
            throw MLSWrapperError.duplicateInsert
        }
        dirty = true
        storage[keyId] = key
    }

    func clear() {
        storage = [:]
    }
}

extension ManagedPreSharedKeyStore: PreSharedKeyStorageProtocol {
    func get(id: Data) throws -> Data? {
        assert(storage[id] != nil)
        return storage[id]
    }
}

extension ManagedPreSharedKeyStore {
    struct Archive: Codable, Equatable {
        var storage: [Data: Data]

        init(storage: [Data: Data] = .init()) {
            self.storage = storage
        }
    }

    public func archive() -> Archive {
        dirty = false
        return .init(storage: storage)
    }
}
