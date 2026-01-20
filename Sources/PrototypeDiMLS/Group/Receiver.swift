//
//  Receiver.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 1/7/26.
//

import DistributedMLS
import Foundation

extension DiMLSPrototype.Group {
    public final class Receiver {
        private let group: M.ReceiveGroup

        private init(group: M.ReceiveGroup) {
            self.group = group
        }

        //for concurrency
        convenience init(newGroupArchive: M.ReceiveGroup.Archive) throws {
            self.init(group: try .init(archive: newGroupArchive))

        }

        public convenience init(archive: Archive) throws {
            self.init(group: try .init(archive: archive.mlsGroup))
        }

        var groupId: Data {
            group.groupId
        }

        func decrypt(message: M.ReceiveGroup.MlsMessage) throws -> DiMLS.AppPlaintext {
            try group.decrypt(appMessage: message)
        }
    }
}

extension DiMLSPrototype.Group.Receiver: ReceiveChannel {
    public typealias WelcomeOutput = ProtoWelcomeOutput<C, M>

    public static func create(welcome: ProtoWelcomeOutput<C, M>) throws -> Self {
        //TODO: check the received group parameters
        try .init(newGroupArchive: welcome.groupArchive)
    }

    public func decrypt(messageData: Data) throws -> DiMLS.AppPlaintext {
        try decrypt(message: M.parse(wireFormat: messageData))
    }
}

extension DiMLSPrototype.Group.Receiver: Archivable {
    public struct Archive: Sendable, Codable {
        let mlsGroup: M.ReceiveGroup.Archive
    }

    public var archive: Archive {
        get throws {
            try .init(mlsGroup: group.archive)
        }
    }

}
