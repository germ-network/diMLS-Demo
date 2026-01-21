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
        let diGroupId: Data
        var mlsGroup: M.SenderGroup
        let identityProvider: DiMLS.TotalGroup<C>.PrototypeSenderView
        //independently of the above, track which remote epoch our
        //members map to (not assumed it's head of the bundle in TotalGroup)
        //this becomes the joinedMembers parameter of the Welcome
        var correspondingRecipientEpoch: [DiMLS.ReferenceID: UInt64]
        var inFlightMap: [DiMLS.ReferenceID: InFlight]

        public init(
            archive: Archive,
            diGroupId: Data,
            identityProvider: DiMLS.TotalGroup<C>.PrototypeSenderView
        ) throws {
            self.diGroupId = diGroupId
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
        totalGroup: DiMLS.TotalGroup<C>,
        sender: C
    ) -> DiMLS.TotalGroup<C>.PrototypeSenderView {
        .init(
            myReferenceId: sender.referenceId,
            totalGroup: totalGroup
        )
    }

    public static func create(
        input: SendChannelInputs<C>,
        identityProvider: DiMLS.TotalGroup<C>.PrototypeSenderView,
        dependency: DiMLS.KeyedDependency?
    ) throws -> Archive {
        let (sendingGroupArchive, _welcome, currentEpoch) = try M.SenderGroup.create(
            myCredential: input.myCredential.encoded,
            adding: input.remotes.values.map { $0.keyPackage.keyPackage },
            dependency: dependency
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
                            dependency: dependency?.dependency,
                            recipientInitKeyData: initKey,
                            recipientInfo: $0.keyPackage.credential.referenceId,
                            epoch: currentEpoch
                        )
                    ).archive
            }
        )
    }

    struct NewMember {
        let credential: DiMLS.CredentialedKeyPackage<C>
        let welcome: DiPrototypeWelcome
    }

    public func commit(input: DiMLS.CommitInput<C>) throws -> (
        commitMessage: DiPrototypeCommit,
        welcomes: [DiPrototypeWelcome]
    ) {
        let adding = input.localOps.compactMap(\.adding)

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
        let headerKey = try mlsGroup.headerKey(diGroupId: diGroupId)
        let (commitMessage, welcomeMessage) = try mlsGroup.commit(
            input: input.basicInput,
            authenticating: .init()
        )

        let epoch = currentEpoch()
        let added: [NewMember] = try {
            guard let welcomeMessage else {
                return []
            }

            return try adding.map { remote in
                .init(
                    credential: remote,
                    welcome: .init(
                        diGroupId: diGroupId,
                        joinedMembers: correspondingRecipientEpoch,
                        mlsWelcome: welcomeMessage,
                        dependency: nil,
                        recipientInitKeyData: try M.initKeyDataFrom(keyPackage: remote.keyPackage),
                        recipientInfo: remote.credential.referenceId,
                        epoch: epoch
                    )
                )
            }
        }()

        try committed(
            commit: commitMessage,
            previousHeader: headerKey,
            adding: added
        )

        let commit = DiPrototypeCommit(
            wireFormat: .init(
                mlsCommit: commitMessage,
                proposal: .init()  //todo! fill in
            ),
            headerKeyData: headerKey.dataRepresentation,  //todo! fill in
            epoch: epoch
        )

        return (commit, added.map(\.welcome))
    }

    //update the inflight map
    private func committed(
        commit: Data,
        previousHeader: SymmetricKey,
        adding: [NewMember]
    ) throws {
        for remote in inFlightMap.values {
            try remote.committed(
                commit: commit,
                epoch: mlsGroup.currentEpoch(),
                headerKey: previousHeader
            )
        }

        for newMember in adding {
            assert(
                inFlightMap[newMember.credential.credential.referenceId] == nil
            )
            let initKey = try M.initKeyDataFrom(
                keyPackage: newMember.credential.keyPackage
            )

            inFlightMap[newMember.credential.credential.referenceId] =
                .new(welcome: newMember.welcome)
        }
    }

    public func currentEpoch() -> UInt64 {
        mlsGroup.currentEpoch()
    }

    public func encrypt(plaintext: Data, authenticating: Data) throws -> [Credential: DiMLS
        .EncryptOutput]
    {
        let privateMessage =
            try mlsGroup
            .encrypt(plaintext: plaintext, authenticating: authenticating)
        let epoch = currentEpoch()

        return try mlsGroup.recipients()
            .map { try Credential(encoded: $0) }
            .reduce(into: [:]) { result, credential in
                let inFlight = try (inFlightMap[credential.referenceId]).tryUnwrap

                let stapled = StapledMessage(
                    appMessage: privateMessage,
                    control: inFlight.current.wireFormat
                )

                let headerEncrypted = try inFlight.current.headerEncrypt(
                    privateMessage: .init(stapled.encode(options: .init())),
                    interface: M.self
                )

                result[credential] =
                    .init(
                        privateMessage: headerEncrypted,  //todo: staple and header encrypt
                        epoch: epoch,
                        additionalCommits: inFlight.previous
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
                proposals: .init(localOps.map(\.basicOperation)),
                //todo - need to get the actual bytes
                dependencies: try dependencies.map {
                    try .init(keyedDependency: $0)
                },
                newSenderLeafNode: newSenderLeafNode
            )
        }
    }
}
