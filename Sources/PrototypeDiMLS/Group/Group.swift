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
        //        var myCredential: C
        let myReferenceId: DiMLS.ReferenceID
        public var totalGroup: DiGroupState<C>

        //MARK: remote state
        public var receivers: [ReferenceID: Receiver]

        //Consider: do we retain remote state for members not in (removed) from
        //total group?

        public var pendingState: DiMLS.PendingState<C>

        //Sending Group
        public var lazySender: LazySendChannel<Sender>

        init(
            myReferenceId: DiMLS.ReferenceID,
            totalGroup: DiGroupState<C>,
            receivers: [ReferenceID: Receiver],
            pendingState: DiMLS.PendingState<C>,
            lazySender: LazySendChannel<Sender>
        ) {
            self.myReferenceId = myReferenceId
            self.totalGroup = totalGroup
            self.receivers = receivers
            self.pendingState = pendingState
            self.lazySender = lazySender
        }

        init(
            myReferenceId: DiMLS.ReferenceID,
            totalGroup: DiGroupState<C>,
            receivers: [ReferenceID: Receiver],
            pendingState: DiMLS.PendingState<C>,
            lazySender: LazySendChannel<Sender>.Archive
        ) throws {
            self.myReferenceId = myReferenceId
            self.totalGroup = totalGroup
            self.receivers = receivers
            self.pendingState = pendingState
            self.lazySender = try .init(
                archive: lazySender,
                identityProvider: .init(
                    myReferenceId: myReferenceId,
                    diGroupState: totalGroup
                )
            )
        }

        public init(archive: Archive) throws {
            let totalGroup = try DiGroupState<C>(archive: archive.totalGroup)
            try self.init(
                myReferenceId: archive.myReferenceId,
                totalGroup: totalGroup,
                receivers: archive.receivers
                    .mapValues {
                        try Receiver(archive: $0)
                    },
                pendingState: .init(archive: archive.pendingState),
                lazySender: try .init(
                    archive: archive.lazySender,
                    identityProvider: .init(
                        myReferenceId: archive.myReferenceId,
                        diGroupState: totalGroup
                    )
                )
            )
        }
    }
}

extension DiMLSPrototype.Group: DiMLS.DiGroup {

    public typealias Credential = C

    public func received(welcome: ProtoWelcomeOutput<C, M>) throws {
        throw SenderGroupError.notImplemented
    }

    public typealias WelcomeOutput = ProtoWelcomeOutput<C, M>

    public func stageAdd(member: DiMLS.CredentialedKeyPackage<C>) throws {
        guard totalGroup.canAdd(member.credential.referenceId) else {
            throw SenderGroupError.unsupported
        }
        try pendingState.stageAdd(member: member)

    }

    //deprecate

    //    public func stageDelete(member: C) throws {
    //        let epoch = try validDelete(member: member)
    //        try pendingState.stageDelete(member: member, epoch: epoch)
    //    }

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
            myReferenceId: myCredential.referenceId,
            totalGroup: .init(
                archive: .init(
                    diGroupId: diGroupId
                        ?? SymmetricKey(
                            size: .bits256
                        ).dataRepresentation,
                    members: [
                        myCredential.referenceId: .init(
                            referenceId: myCredential.referenceId,
                            epochs: [.init(epoch: epoch, credential: myCredential.encoded)]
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
                referenceId: senderCredential.referenceId,
                credential: senderCredential.encoded,
                epoch: receivedGroup.welcomeEpoch
            )

        for recipient in recipients {
            let credential = try C(encoded: recipient)
            assert(members[credential.referenceId] == nil)
            if let epoch = joinedMembers[credential.referenceId] {
                members[credential.referenceId] =
                    .create(
                        referenceId: credential.referenceId,
                        credential: credential.encoded,
                        epoch: epoch
                    )
            } else {
                members[credential.referenceId] =
                    .create(referenceId: credential.referenceId)
            }
        }

        return .init(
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
            lazySender: LazySendChannel<Sender>
                .queued(receivedGroup.keyedDependency)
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

    //    public func stapledEncrypt(
    //        plaintext: Data
    //    ) throws -> DiMLS.PrivateMessage<C> {
    //        let commitEffect = try commitIfNecessary()
    //
    //        //encrypt with the current ratchet tree
    //        throw SenderGroupError.notImplemented
    //    }
}

extension DiMLSPrototype.Group: Archivable {
    public struct Archive: Sendable, Codable {
        let myReferenceId: DiMLS.ReferenceID
        let totalGroup: DiGroupState<C>.Archive
        let receivers: [ReferenceID: Receiver.Archive]
        let pendingState: DiMLS.PendingState<C>.Archive
        let lazySender: LazySendChannel<Sender>.Archive
    }

    public var archive: Archive {
        get throws {
            .init(
                myReferenceId: myReferenceId,
                totalGroup: totalGroup.archive,
                receivers: try receivers.mapValues { try $0.archive },
                pendingState: try pendingState.archive,
                lazySender: try lazySender.archive
            )
        }
    }
}

extension DiMLSPrototype.Group {
    ///returns the last known epoch of the member to be removed
    //    private func validDelete(member: C) throws -> UInt64 {
    //        guard let remoteState = remoteStates[member.referenceId] else {
    //            throw SenderGroupError.notCurrentMember
    //        }
    //
    //        //could dedupe with pendingFollowOps, or defer to commit creation
    //        return try (remoteState.epochs.last?.epochCounter).tryUnwrap
    //    }

    //    private func commit(input: CommitInput) throws -> CommitEffect {
    //        var newRemotes: [DiMLS.CredentialedKeyPackage<C>] = []
    //
    //        //modify group
    //        for action in input.proposals {
    //            switch action {
    //            case .add(let credentialKeyPackage):
    //                newRemotes.append(credentialKeyPackage)
    //            case .delete(let credential, at: let epoch):
    //                throw SenderGroupError.notImplemented
    //            }
    //        }
    //
    //        let (commitMessage, welcome) = try lazySendingGroup().commit(
    //            input: input.basicInput,
    //            authenticating: .init()
    //        )
    //
    //        //load the new commit in each remote group
    //        //        let commitMessage = try commitOutput.commitMessage.toBytes()
    //
    //        let newEpoch = try lazySendingGroup().currentEpoch()
    //        for remote in remoteStates.values {
    //            remote
    //                .newLocal(
    //                    commit: .commit(
    //                        .init(
    //                            wireFormat: .init(
    //                                mlsCommit: commitMessage,
    //                                //todo: propose new leaf node
    //                                proposal: .init()
    //                            ),
    //                            //todo: symmetric header key data
    //                            headerKeyData: .init(),
    //                            epoch: newEpoch
    //                        )
    //                    )
    //                )
    //        }
    //
    //        if !newRemotes.isEmpty {
    //            let welcome = try (welcome.tryUnwrap)
    //
    //            for newRemote in newRemotes {
    //                let referenceId = newRemote.credential.referenceId
    //
    //                guard remoteStates[referenceId] == nil else {
    //                    throw SenderGroupError.duplicateMember
    //                }
    //
    //                let diWelcome = DiPrototypeWelcome(
    //                    diGroupContext: totalGroup.archive,
    //                    mlsWelcome: welcome,
    //                    recipientInitKeyData:
    //                        try M.initKeyDataFrom(keyPackage: newRemote.keyPackage),
    //                    recipientInfo: referenceId,
    //                    epoch: newEpoch
    //                )
    //
    //                remoteStates[referenceId] = .new(diWelcome: diWelcome)
    //
    //                try totalGroup.added(member: newRemote.credential.referenceId)
    //            }
    //        }
    //
    //        return .init(
    //            didIntroduceNewPubKey: input.newSenderLeafNode,
    //            localOps: [],
    //            followOps: [],
    //            dependencies: [:]
    //        )
    //    }

    //    private func currentEpochEncrypt(message: Data, authenticating: Data) throws -> Data {
    //        try lazySendingGroup().encrypt(plaintext: message, authenticating: authenticating)
    //    }
}
