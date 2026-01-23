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
        let referenceId: DiMLS.ReferenceID
        private let group: M.ReceiveGroup
        private let headerKeys: [HeaderKey]

        private init(
            referenceId: DiMLS.ReferenceID,
            group: M.ReceiveGroup,
            headerKeys: [HeaderKey]
        ) {
            self.referenceId = referenceId
            self.group = group
            self.headerKeys = headerKeys
        }

        public convenience init(archive: Archive) throws {
            self.init(
                referenceId: archive.referenceId,
                group: try .init(archive: archive.mlsGroup),
                headerKeys: archive.headerKeys
            )
        }

        var groupId: Data {
            group.groupId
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
        ciphertext: Data,
        diGroupId: Data,
    ) throws -> DistributedMLS.DiMLS.DecryptOutput<C>? {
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

        let commitResult: DiMLS.CommitResult<C>?
        if epoch == commitMessage.epoch() {
            let covering = try commitWireformat.coveredProposals.map {
                try M.parse(wireFormat: $0)
            }
            let added = try apply(commit: commitMessage, covering: covering)
            commitResult = .init(
                added: added,
                keyedDependency: .init(
                    dependency: .init(
                        pskSource: referenceId,
                        epoch: group.epoch),
                    keyData:
                        try group
                        .exportDependencyKey(diGroupContext: diGroupId)
                )
            )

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
        commit: M.ReceiveGroup.MlsMessage,
        covering: [M.ReceiveGroup.MlsMessage]
    ) throws -> [C] {
        let added = try group.apply(commit: commit, covering: covering)
        return try added.map { try C.init(encoded: $0) }
    }
}

extension DiMLSPrototype.Group.Receiver: Archivable {
    public struct Archive: Sendable, Codable {
        let referenceId: DiMLS.ReferenceID
        let mlsGroup: M.ReceiveGroup.Archive
        let headerKeys: [HeaderKey]
    }

    public var archive: Archive {
        get throws {
            try .init(
                referenceId: referenceId,
                mlsGroup: group.archive,
                headerKeys: headerKeys
            )
        }
    }

}
