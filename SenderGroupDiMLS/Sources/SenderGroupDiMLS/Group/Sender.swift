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
        let identityProvider: DiGroupState<C>.PrototypeSenderView
        //independently of the above, track which remote epoch our
        //members map to (not assumed it's head of the bundle in TotalGroup)
        //this becomes the joinedMembers parameter of the Welcome
        var correspondingRecipientEpoch: [DiMLS.ReferenceID: UInt64]
        var inFlightMap: [DiMLS.ReferenceID: InFlight]

        private init(
            mlsGroup: M.SenderGroup,
            identityProvider: DiGroupState<C>.PrototypeSenderView,
            correspondingRecipientEpoch: [DiMLS.ReferenceID: UInt64],
            inFlightMap: [DiMLS.ReferenceID: InFlight]
        ) {
            self.mlsGroup = mlsGroup
            self.identityProvider = identityProvider
            self.correspondingRecipientEpoch = correspondingRecipientEpoch
            self.inFlightMap = inFlightMap
        }

        //        private init(mlsGroup: M.SenderGroup) {
        //            self.mlsGroup = mlsGroup
        //        }

        public init(
            archive: Archive,
            identityProvider: DiGroupState<C>.PrototypeSenderView
        ) throws {
            self.mlsGroup = try .init(archive: archive.mlsGroup)
            self.identityProvider = identityProvider
            self.correspondingRecipientEpoch = archive.correspondingRecipientEpoch
            self.inFlightMap = try archive.inFlight
                .mapValues { try .init(archive: $0) }
        }

    }
}

extension DiMLSPrototype.Group.Sender {
    //indexed by the reference id
    public final class InFlight {
        var lastAcknowledgedEpoch: DiMLS.EpochID?
        var current: ControlMessageState
        var previous: [DiMLS.EpochCommit]

        init(
            lastAcknowledgedEpoch: DiMLS.EpochID? = nil,
            current: ControlMessageState,
            previous: [DiMLS.EpochCommit]
        ) {
            self.lastAcknowledgedEpoch = lastAcknowledgedEpoch
            self.current = current
            self.previous = previous
        }
    }
}

extension DiMLSPrototype.Group.Sender.InFlight: Archivable {
    public convenience init(archive: Archive) throws {
        self.init(
            lastAcknowledgedEpoch: archive.lastAcknowledgedEpoch,
            current: try .init(archive: archive.current),
            previous: archive.previous
        )
    }

    public struct Archive: Codable, Sendable {
        let lastAcknowledgedEpoch: DiMLS.EpochID?
        let current: ControlMessageState.Archive
        let previous: [DiMLS.EpochCommit]
    }

    var archive: Archive {
        .init(
            lastAcknowledgedEpoch: lastAcknowledgedEpoch,
            current: current.archive,
            previous: previous
        )
    }
}

extension DiMLSPrototype.Group.Sender: SendChannel {
    public func commit(input: DiMLS.CommitInput<C>) throws -> (
        commitMessage: DiPrototypeCommit,
        welcomes: [DiPrototypeWelcome]
    ) {
        let adding = input.proposals.compactMap(\.adding)

        //
        //
        //        let addProposals = try mlsGroup.proposeAddMembers(keyPackages: adding)
        //
        //        //insert PSK
        //
        //        //update my node if necessary
        //
        //        let commitOutput = try mlsGroup.commit(authenticatedData: authenticating)
        //
        //        let commitResult = try mlsGroup.processIncomingMessage(message: commitOutput.commitMessage)
        //
        let (commitMessage, welcomeMessage) = try mlsGroup.commit(
            input: input.basicInput,
            authenticating: .init()
        )

        let epoch = mlsGroup.currentEpoch()
        let commit = DiPrototypeCommit(
            wireFormat: .init(
                mlsCommit: commitMessage,
                proposal: .init()  //todo! fill in
            ),
            headerKeyData: .init(),  //todo! fill in
            epoch: epoch
        )

        guard let welcomeMessage else {
            return (commit, [])
        }

        let welcomes = try adding.map { remote in
            let initKey = try M.initKeyDataFrom(keyPackage: remote.keyPackage)

            return DiPrototypeWelcome(
                diGroupId: identityProvider.diGroupState.diGroupId,
                joinedMembers: correspondingRecipientEpoch,
                mlsWelcome: welcomeMessage,
                recipientInitKeyData: initKey,  //todo: fill out
                recipientInfo: remote.credential.referenceId,
                epoch: epoch
            )
        }

        return (commit, welcomes)
    }

    public func currentEpoch() -> UInt64 {
        mlsGroup.currentEpoch()
    }

    public func encrypt(plaintext: Data, authenticating: Data) throws -> [(
        Credential, DiMLS.EncryptOutput
    )] {
        let privateMessage =
            try mlsGroup
            .encrypt(plaintext: plaintext, authenticating: authenticating)
        let epoch = currentEpoch()

        return try mlsGroup.recipients()
            .map { try Credential(encoded: $0) }
            .map {
                let inFlight =
                    inFlightMap[$0.referenceId]?
                    .previous ?? []

                return (
                    $0,
                    .init(
                        privateMessage: privateMessage,  //todo: staple and header encrypt
                        epoch: epoch,
                        additionalCommits: inFlight
                    )
                )
            }

    }

    public struct Archive: Sendable, Codable {
        let mlsGroup: M.SenderGroup.Archive
        let correspondingRecipientEpoch: [DiMLS.ReferenceID: UInt64]
        let inFlight: [DiMLS.ReferenceID: InFlight.Archive]

        static func newEmpty(mlsGroupArchive: M.SenderGroup.Archive) -> Self {
            .init(
                mlsGroup: mlsGroupArchive,
                correspondingRecipientEpoch: [:],
                inFlight: [:]
            )
        }
    }

    public var archive: Archive {
        get throws {
            try .init(
                mlsGroup: mlsGroup.archive,
                correspondingRecipientEpoch: correspondingRecipientEpoch,
                inFlight: inFlightMap.mapValues(\.archive)
            )
        }
    }
}

extension DiMLS.CommitInput {
    var basicInput: BasicMLSCommitInput {
        get throws {
            .init(
                proposals: .init(proposals.map(\.basicOperation)),
                //todo - need to get the actual bytes
                dependencies: [],
                newSenderLeafNode: newSenderLeafNode
            )
        }
    }
}
