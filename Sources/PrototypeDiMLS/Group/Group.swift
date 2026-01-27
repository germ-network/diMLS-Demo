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
    public final class Group {
        //for conciseness
        public typealias ReferenceID = DiMLS.ReferenceID
        typealias EpochID = DiMLS.EpochID

        //MARK: Membership
        public let myReferenceId: DiMLS.ReferenceID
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

        public convenience init(archive: Archive) throws {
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
                            .claimed(
                                [
                                    .init(
                                        epoch: epoch,
                                        credential: myCredential.encoded,
                                        recipients: [],
                                        keyedDependency: nil,
                                        newDependencies: [:],
                                        baseDependencies: [:]
                                    )
                                ]
                            )

                        //                            .create(
                        //                                credential: myCredential.encoded,
                        //                                epoch: epoch
                        //                            )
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
        let (myCredentialData, sender, recipients) = try M.ReceiveGroup
            .createBundleFrom(
                receivedGroup: receivedGroup.groupArchive.mlsGroup
            )

        let senderCredential = try C(encoded: sender)
        let myCredential = try C(encoded: myCredentialData)

        var members = [DiMLS.ReferenceID: DiMLS.TotalGroup<C>.Membership.Archive]()

        let joinedMembers = receivedGroup.diWelcome.joinedMembers

        let priorDependencies: [ReferenceID: DiMLS.EpochID] = {
            if let dependency = receivedGroup.diWelcome.dependency {
                [dependency.pskSource: dependency.epoch]
            } else {
                [:]
            }
        }()

        members[senderCredential.referenceId] =
            .claimed(
                [
                    .init(
                        epoch: receivedGroup.welcomeEpoch,
                        credential: senderCredential.encoded,
                        recipients:
                            recipients
                            .map { .init(credential: $0, acknowledged: false) },
                        keyedDependency: receivedGroup.keyedDependency,
                        newDependencies: priorDependencies,
                        baseDependencies: priorDependencies
                    )
                ]
            )

        //interesting - for now not known which peers were added this epoch
        for recipient in recipients {
            let credential = try C(encoded: recipient)
            assert(members[credential.referenceId] == nil)
            if let epoch = joinedMembers[credential.referenceId] {
                members[credential.referenceId] = .known
            } else {
                let keyedDependency = try receivedGroup.keyedDependency.tryUnwrap
                members[credential.referenceId] = .invited([keyedDependency])
            }
        }

        return try .init(
            diGroupId: receivedGroup.diGroupId,
            myReferenceId: myCredential.referenceId,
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
            lazySender: .queued
        )
    }

    public func prepareCommit() throws -> DiMLS.CommitInput<Credential> {
        try pendingState.prepareCommit()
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
