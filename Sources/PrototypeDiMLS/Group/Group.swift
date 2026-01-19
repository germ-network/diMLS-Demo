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
        public var totalGroup: DiGroupState<C>

        //MARK: remote state
        public var receivers: [ReferenceID: Receiver]

        //Consider: do we retain remote state for members not in (removed) from
        //total group?

        public var pendingState: DiMLS.PendingState<C>

        //Sending Group
        public var lazySender: LazySendChannel<Sender>

        init(
            diGroupId: Data,
            myReferenceId: DiMLS.ReferenceID,
            totalGroup: DiGroupState<C>,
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
                    diGroupState: totalGroup
                )
            )
        }

        public init(archive: Archive) throws {
            let totalGroup = try DiGroupState<C>(archive: archive.totalGroup)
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

    public func received(welcome: ProtoWelcomeOutput<C, M>) throws {
        //we only successfully process the welcome if we already had the
        //epoch it depended on

        //should check the welcome fills a gap in our total group
        try totalGroup.readyToWelcome(credential: welcome.sender)

        //then fill it

        throw SenderGroupError.notImplemented
    }

    private func readyToWelcome(credential: Credential) throws {
        try totalGroup.readyToWelcome(credential: credential)

        guard receivers[credential.referenceId] == nil else {
            throw DiMLSError.duplicateMember
        }
    }

    public typealias WelcomeOutput = ProtoWelcomeOutput<C, M>

    public func stageAdd(member: DiMLS.CredentialedKeyPackage<C>) throws {
        guard totalGroup.canAdd(member.credential.referenceId) else {
            throw SenderGroupError.unsupported
        }
        try pendingState.stageAdd(member: member)

    }

    //    public func stageNewLocalKeyMaterial() throws {
    //
    //    }
    //
    //    public func receive(ciphertext: Data, from: C) throws -> DiMLS.DecryptOutput {
    //        throw SenderGroupError.notImplemented
    //    }
    //
    //    public func inFlightFor(remote: C) throws -> [Data] {
    //        throw SenderGroupError.notImplemented
    //    }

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
        receivedGroup: ProtoWelcomeOutput<C, M>,
        keyPackages: [ReferenceID: Data],
    ) throws -> Self {
        let (myCredential, sender, recipients) = try M.ReceiveGroup
            .createBundleFrom(receivedGroup: receivedGroup.groupArchive)

        let senderCredential = try C(encoded: sender)

        var members = [DiMLS.ReferenceID: DiGroupState<C>.Membership.Archive]()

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
                    newGroupArchive: receivedGroup.groupArchive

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
            result.localOps.insert(action.value)
        }

        //inject causal dependency if needed
        //TODO

        //broadcast new keys if necessary
        //TODO

        return result
    }

    //    public func encrypt(
    //        plaintext: Data,
    //        authenticating: Data
    //    ) throws -> DiMLS.PrivateMessage<C> {
    //        let commitEffect = try commitIfNecessary()
    //
    //        let encrypted = try lazySendingGroup().encrypt(
    //            plaintext: plaintext,
    //            authenticating: authenticating,
    //        )
    //
    //        return .init(
    //            body: encrypted,
    //            epoch: try lazySendingGroup().currentEpoch(),
    //            sender: myCredential,
    //            addressees: try lazySendingGroup().recipients()
    //                .map { try .init(encoded: $0) }
    //        )
    //    }
}

extension DiMLSPrototype.Group: Archivable {
    public struct Archive: Sendable, Codable {
        let diGroupId: Data
        let myReferenceId: DiMLS.ReferenceID
        let totalGroup: DiGroupState<C>.Archive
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
