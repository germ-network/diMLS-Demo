//
//  SendChannel.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 1/6/26.
//

import DiMLS
import Foundation

extension DiMLSPrototype.Group {
    public final class Sender {
        var mlsGroup: M.SenderGroup

        private init(mlsGroup: M.SenderGroup) {
            self.mlsGroup = mlsGroup
        }

        public init(archive: Archive) throws {
            self.mlsGroup = try .init(archive: archive.mlsGroup)
        }
    }
}

extension DiMLSPrototype.Group.Sender: SendChannel {
    public func encrypt(plaintext: Data, authenticating: Data) throws -> Data {
        try mlsGroup.encrypt(plaintext: plaintext, authenticating: authenticating)
    }

    public struct Archive: Sendable, Codable {
        let mlsGroup: M.SenderGroup.Archive
    }

    public var archive: Archive {
        get throws {
            try .init(mlsGroup: mlsGroup.archive)
        }
    }
}
