//
//  SendChannel.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 1/6/26.
//

import Crypto
import DistributedMLS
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

        static func new(welcome: DiPrototypeWelcome) -> Self {
            .init(
                lastAcknowledgedEpoch: nil,
                current: .welcome(welcome),
                previous: []
            )
        }

        init(
            lastAcknowledgedEpoch: DiMLS.EpochID? = nil,
            current: ControlMessageState,
            previous: [DiMLS.EpochCommit]
        ) {
            self.lastAcknowledgedEpoch = lastAcknowledgedEpoch
            self.current = current
            self.previous = previous
        }

        func committed(
            commit: Data,
            epoch: DiMLS.EpochID,
            headerKey: SymmetricKey
        ) throws {
            //current into previous
            let archived = current.epochCommit

            if let last = previous.last {
                assert(archived.epoch == last.epoch + 1)
            }
            previous.append(archived)

            current = .commit(
                .init(
                    //todo: propose and pass in proposals
                    wireFormat: .init(mlsCommit: commit, proposal: .init()),
                    headerKeyData: headerKey.dataRepresentation,
                    epoch: epoch
                )
            )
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
    public static func identityProvider(
        totalGroup: DiGroupState<C>,
        sender: C
    ) -> DiGroupState<C>.PrototypeSenderView {
        .init(
            myReferenceId: sender.referenceId,
            diGroupState: totalGroup
        )
    }

    public static func create(
        input: SendChannelInputs<C>,
        identityProvider: DiGroupState<C>.PrototypeSenderView
    ) throws -> Archive {
        let (sendingGroupArchive, _welcome, currentEpoch) = try M.SenderGroup.create(
            myCredential: input.myCredential.encoded,
            adding: input.remotes.values.map { $0.keyPackage.keyPackage }
        )

        let welcome = try _welcome.tryUnwrap

        return .init(
            mlsGroup: sendingGroupArchive,
            correspondingRecipientEpoch: input.correspondingRecipientEpoch,
            inFlight: try input.remotes.mapValues {
                let initKey =
                    try M
                    .initKeyDataFrom(keyPackage: $0.keyPackage.keyPackage)
                return DiMLSPrototype.Group.Sender.InFlight
                    .new(
                        welcome: .init(
                            diGroupId: input.diGroupID,
                            joinedMembers: input.correspondingRecipientEpoch,
                            mlsWelcome: welcome,
                            recipientInitKeyData: initKey,
                            recipientInfo: $0.keyPackage.credential.referenceId,
                            epoch: currentEpoch
                        )
                    ).archive
            }
        )
    }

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

        try committed(
            commit: commitMessage,
            adding: {
                guard let welcomeMessage else {
                    return nil
                }

                return (welcomeMessage, adding)
            }()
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

    //update the inflight map
    private func committed(
        commit: Data,
        adding: (Data, [DiMLS.CredentialedKeyPackage<C>])?
    ) throws {
        let diGroupId = identityProvider.diGroupState.diGroupId

        for remote in inFlightMap.values {
            try remote.committed(
                commit: commit,
                epoch: mlsGroup.currentEpoch(),
                headerKey:
                    mlsGroup
                    .headerKey(diGroupId: diGroupId)
            )
        }

        if let (welcome, added) = adding {
            let epoch = currentEpoch()

            for newCredential in added {
                assert(inFlightMap[newCredential.credential.referenceId] == nil)
                let initKey = try M.initKeyDataFrom(
                    keyPackage: newCredential.keyPackage
                )

                inFlightMap[newCredential.credential.referenceId] =
                    .new(
                        welcome: .init(
                            diGroupId: diGroupId,
                            joinedMembers: correspondingRecipientEpoch,
                            mlsWelcome: welcome,
                            recipientInitKeyData: initKey,
                            recipientInfo: newCredential.credential.referenceId,
                            epoch: epoch
                        )
                    )
            }
        }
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
                let inFlight = try (inFlightMap[$0.referenceId]).tryUnwrap

                let stapled = StapledMessage(
                    appMessage: privateMessage,
                    control: inFlight.current.wireFormat
                )

                let headerEncrypted = try inFlight.current.headerEncrypt(
                    privateMessage: .init(stapled.encode(options: .init())),
                    interface: M.self
                )

                return (
                    $0,
                    .init(
                        privateMessage: headerEncrypted,  //todo: staple and header encrypt
                        epoch: epoch,
                        additionalCommits: inFlight.previous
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
