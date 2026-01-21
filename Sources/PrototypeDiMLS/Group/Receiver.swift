//
//  Receiver.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 1/7/26.
//

import Crypto
import DistributedMLS
import Foundation

extension DiMLSPrototype.Group {
    public final class Receiver {
        private let group: M.ReceiveGroup
        private let headerKeys: [HeaderKey]

        private init(
            group: M.ReceiveGroup,
            headerKeys: [HeaderKey]
        ) {
            self.group = group
            self.headerKeys = headerKeys
        }

        public convenience init(archive: Archive) throws {
            self.init(
                group: try .init(archive: archive.mlsGroup),
                headerKeys: archive.headerKeys
            )
        }

        var groupId: Data {
            group.groupId
        }

        func apply(commit: M.ReceiveGroup.MlsMessage) throws {

        }

        func decrypt(message: M.ReceiveGroup.MlsMessage) throws -> DiMLS.AppPlaintext {
            try group.decrypt(appMessage: message)
        }

        public struct HeaderKey: Codable, Sendable {
            let epoch: DiMLS.EpochID
            private let keyData: Data

            init(epoch: DiMLS.EpochID, keyData: Data) {
                self.epoch = epoch
                self.keyData = keyData
            }

            func decrypt(ciphertext: Data) throws -> Data? {
                return try ChaChaPoly.open(
                    .init(combined: ciphertext),
                    using: .init(data: keyData)
                )
            }
        }
    }
}

extension DiMLSPrototype.Group.Receiver: ReceiveChannel {

    public static func create(welcome: DiMLSPrototype.Group.ProtoWelcomeOutput) throws -> Self {
        //TODO: check the received group parameters
        try .init(archive: welcome.groupArchive)
    }

    public func decrypt(messageData: Data) throws -> DiMLS.AppPlaintext {
        try decrypt(message: M.parse(wireFormat: messageData))
    }

    public func received(
        ciphertext: Data
    ) throws -> DistributedMLS.DiMLS.DecryptOutput? {
        //first header decrypt
        let result: (DiMLS.EpochID, Data)? = {
            for epoch in headerKeys {
                if let result = try? epoch.decrypt(ciphertext: ciphertext) {
                    return (epoch.epoch, result)
                }
            }
            return nil
        }()

        guard let (epoch, headerDecrypted) = result else {
            return nil
        }

        //then unstaple
        let stapled = try StapledMessage(cbor: headerDecrypted)
        guard case .commit(let commitWireformat) = stapled.control else {
            throw PrototypeDiGroupError.unsupported
        }
        //process commit if necessary
        let commitMessage = try M.parse(wireFormat: commitWireformat.mlsCommit)
        guard
            commitMessage
                .privateMessageContentType() == PrivateMessageContentType.commit.rawValue
        else {
            throw PrototypeDiGroupError.unsupported
        }

        let commitResult: DiMLS.CommitResult?
        if epoch == commitMessage.epoch() {
            commitResult = try apply(commit: commitMessage)
        } else {
            commitResult = nil
        }

        //process appMessage
        let privateMessage = try M.parse(wireFormat: stapled.appMessage)
        return .init(
            appPlaintext: try decrypt(message: privateMessage),
            commitResult: commitResult
        )
    }

    private func apply(
        commit: M.ReceiveGroup.MlsMessage
    ) throws -> DiMLS.CommitResult {
        let added = try group.apply(commit: commit)
        return .init()
    }
}

extension DiMLSPrototype.Group.Receiver: Archivable {
    public struct Archive: Sendable, Codable {
        let mlsGroup: M.ReceiveGroup.Archive
        let headerKeys: [HeaderKey]
    }

    public var archive: Archive {
        get throws {
            try .init(mlsGroup: group.archive, headerKeys: headerKeys)
        }
    }

}
