//
//  Group.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 12/29/25.
//

import Crypto
import DistributedMLS
import Foundation
import os

extension DiMLSPrototype {
    public actor Group {
        //for conciseness
        public typealias ReferenceID = DiMLS.ReferenceID
        typealias EpochID = DiMLS.EpochID

        //MARK: Membership
        let myReferenceId: DiMLS.ReferenceID
        public nonisolated let diGroupId: Data
        public var totalGroup: DiMLS.TotalGroup<C>

        //MARK: remote state
        public var receivers: [ReferenceID: Receiver]

        public var pendingState: DiMLS.PendingState<C>

        //Sending Group
        public var lazySender: LazySendChannel<Sender>

        init(
            diGroupId: Data,
            myReferenceId: DiMLS.ReferenceID,
            totalGroup: DiMLS.TotalGroup<C>,
            receivers: [ReferenceID: Receiver],
            pendingState: DiMLS.PendingState<C>,
            lazySender: LazySendChannel<Sender>.Archive
        ) throws {
            self.diGroupId = diGroupId
            self.myReferenceId = myReferenceId
            self.totalGroup = totalGroup
            self.receivers = receivers
            self.pendingState = pendingState
            self.lazySender = try .init(
                archive: lazySender,
                diGroupId: diGroupId,
                identityProvider: .init(
                    myReferenceId: myReferenceId,
                    totalGroup: totalGroup
                )
            )
        }

        public init(archive: Archive) throws {
            let totalGroup = try DiMLS.TotalGroup<C>(archive: archive.totalGroup)
            try self.init(
                diGroupId: archive.diGroupId,
                myReferenceId: archive.myReferenceId,
                totalGroup: totalGroup,
                receivers: archive.receivers
                    .mapValues {
                        try Receiver(archive: $0)
                    },
                pendingState: .init(archive: archive.pendingState),
                lazySender: archive.lazySender

            )
        }
    }
}

extension DiMLSPrototype.Group: DiMLS.DiGroup {
    public typealias Credential = C

    public typealias WelcomeOutput = ProtoWelcomeOutput

    public func stageAdd(member: DiMLS.CredentialedKeyPackage<C>) throws {
        guard totalGroup.canAdd(member.credential.referenceId) else {
            throw PrototypeDiGroupError.unsupported
        }
        try pendingState.stageAdd(member: member)

    }

    //    public func stageNewLocalKeyMaterial() throws {
    //
    //    }
    //

    public func received(privateMessage: Data) throws -> DiMLS.AppPlaintext {
        let message = try M.parse(wireFormat: privateMessage)
        guard
            message
                .privateMessageContentType() == PrivateMessageContentType.application.rawValue
        else {
            throw PrototypeDiGroupError.generic("incorrect message type")
        }
        let messageGroupId = try message.groupId().tryUnwrap

        return try receivers.values
            .filter { $0.groupId == messageGroupId }
            .expectOne
            .decrypt(message: message)
    }

    public func received(
        ciphertext: Data,
        //helpful to have a hint here or you have to cycle through each send group
        //as we use 1:1 channels this can be imferred from the channel
        senderHint: DiMLS.ReferenceID?
    ) throws -> DistributedMLS.DiMLS.DecryptOutput {
        let matching: [Receiver] = try {
            return if let senderHint {
                [try receivers[senderHint].tryUnwrap]
            } else {
                .init(receivers.values)
            }
        }()

        for receiver in matching {
            if let result = try receiver.received(ciphertext: ciphertext) {
                return result
            }
        }

        throw DiMLSError.decryptFallthrough
    }

    static func create(
        diGroupId: Data?,
        myCredential: C
    ) throws -> Self {
        let (archive, welcome, epoch) = try M.SenderGroup
            .create(
                myCredential: myCredential.encoded,
                adding: [],
                dependency: nil
            )
        assert(welcome == nil)

        return try .init(
            diGroupId: diGroupId
                ?? SymmetricKey(
                    size: .bits256
                ).dataRepresentation,
            myReferenceId: myCredential.referenceId,
            totalGroup: .init(
                archive: .init(
                    members: [
                        myCredential.referenceId:
                            .create(
                                credential: myCredential.encoded,
                                epoch: epoch
                            )
                    ]
                )
            ),
            receivers: [:],
            pendingState: .create(),
            lazySender: .ready(.newEmpty(mlsGroupArchive: archive))
        )
    }

    public static func create(
        receivedGroup: ProtoWelcomeOutput,
        keyPackages: [ReferenceID: Data],
    ) throws -> Self {
        let (myCredential, sender, recipients) = try M.ReceiveGroup
            .createBundleFrom(
                receivedGroup: receivedGroup.groupArchive.mlsGroup
            )

        let senderCredential = try C(encoded: sender)

        var members = [DiMLS.ReferenceID: DiMLS.TotalGroup<C>.Membership.Archive]()

        let joinedMembers = receivedGroup.diWelcome.joinedMembers

        members[senderCredential.referenceId] =
            .create(
                credential: senderCredential.encoded,
                epoch: receivedGroup.welcomeEpoch
            )

        for recipient in recipients {
            let credential = try C(encoded: recipient)
            assert(members[credential.referenceId] == nil)
            if let epoch = joinedMembers[credential.referenceId] {
                members[credential.referenceId] =
                    .create(
                        credential: credential.encoded,
                        epoch: epoch
                    )
            } else {
                let keyedDependency = try receivedGroup.keyedDependency.tryUnwrap
                members[credential.referenceId] = .invited([keyedDependency])
            }
        }

        return try .init(
            diGroupId: receivedGroup.diGroupId,
            myReferenceId: try Credential(encoded: myCredential).referenceId,
            totalGroup: try .init(
                diWelcome: receivedGroup.diWelcome,
                members: members
            ),
            receivers: [
                senderCredential.referenceId: try .init(
                    archive: receivedGroup.groupArchive
                )
            ],
            pendingState: .create(),
            lazySender: .queued(receivedGroup.keyedDependency)
        )
    }

    public func prepareCommit() throws -> DiMLS.CommitInput<Credential> {
        assert(pendingState.commitNeeded)
        var result = DiMLS.CommitInput<Credential>()
        //first follow remote ops
        //TODO

        //then perform own actions if not redundant
        for action in pendingState.pendingLocalOps {
            result.localOps.insert(action)
        }

        //inject causal dependency if needed
        //TODO

        //broadcast new keys if necessary
        //TODO

        return result
    }
}

extension DiMLSPrototype.Group: Archivable {
    public struct Archive: Sendable, Codable {
        let diGroupId: Data
        let myReferenceId: DiMLS.ReferenceID
        let totalGroup: DiMLS.TotalGroup<C>.Archive
        let receivers: [ReferenceID: Receiver.Archive]
        let pendingState: DiMLS.PendingState<C>.Archive
        let lazySender: LazySendChannel<Sender>.Archive
    }

    public var archive: Archive {
        get throws {
            .init(
                diGroupId: diGroupId,
                myReferenceId: myReferenceId,
                totalGroup: totalGroup.archive,
                receivers: try receivers.mapValues { try $0.archive },
                pendingState: try pendingState.archive,
                lazySender: try lazySender.archive
            )
        }
    }
}
