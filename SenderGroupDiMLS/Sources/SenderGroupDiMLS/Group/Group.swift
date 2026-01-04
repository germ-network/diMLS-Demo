//
//  Group.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 12/29/25.
//

import Crypto
import DiMLS
import Foundation
import os

extension DiMLSPrototype {
    public actor Group {
        //for conciseness
        public typealias ReferenceID = DiMLS.ReferenceID
        typealias EpochID = DiMLS.EpochID

        //MARK: Membership
        var myCredential: C
        public var totalGroup: DiGroupContext

        //MARK: remote state
        public var remoteStates: [ReferenceID: RemoteState]

        //Consider: do we retain remote state for members not in (removed) from
        //total group?

        private var pendingState: PendingState

        //Sending Group
        private var sendingState: SendingState

        init(
            myCredential: C,
            totalGroup: DiGroupContext,
            remoteStates: [ReferenceID: RemoteState],
            pendingState: PendingState,
            sendingState: SendingState.Archive
        ) throws {
            self.myCredential = myCredential
            self.totalGroup = totalGroup
            self.remoteStates = remoteStates
            self.pendingState = pendingState
            self.sendingState = try .init(archive: sendingState)
        }

        public init(archive: Archive) throws {
            try self.init(
                myCredential: try .init(encoded: archive.myCredential),
                totalGroup: .init(archive: archive.totalGroup),
                remoteStates: archive.remoteStates.mapValues { try .init(archive: $0) },
                pendingState: .init(archive: archive.pendingState),
                sendingState: archive.sendingGroup
            )
        }

        func lazySendingGroup() throws -> M.SenderGroup {
            switch sendingState {
            case .queued(_):
                try createSendGroup()
            case .group(let senderGroup):
                senderGroup
            }
        }

        private func createSendGroup() throws -> M.SenderGroup {
            let keyPackages = try sendingState.asQueued
            guard totalGroup.count == keyPackages.count + 1 else {
                throw SenderGroupError.incorrectSendState
            }

            //create group with known total members
            let (sendingGroupArchive, _welcome, currentEpoch) = try M.SenderGroup.create(
                myCredential: myCredential.encoded,
                adding: .init(keyPackages.values)
            )

            let welcome = try _welcome.tryUnwrap

            for (memberId, keyPackage) in keyPackages {
                let diWelcome = DiPrototypeWelcome(
                    diGroupContext: totalGroup.archive,
                    mlsWelcome: welcome,
                    recipientInitKeyData:
                        try M
                        .initKeyDataFrom(
                            keyPackage: keyPackage
                        ),
                    recipientInfo: memberId,
                    epoch: currentEpoch
                )

                if let remoteState = remoteStates[memberId] {
                    try remoteState.queue(diWelcome: diWelcome)
                } else {
                    remoteStates[memberId] = .new(diWelcome: diWelcome)
                }
            }

            sendingState = .group(try .init(archive: sendingGroupArchive))

            return try sendingState.asGroup
        }
    }
}

extension DiMLSPrototype.Group: DiMLS.DiGroup {
    public typealias Invitation = SenderInvitation<C, M>

    public var totalCount: Int {
        totalGroup.count
    }

    public func stageAdd(member: DiMLS.CredentialedKeyPackage<C>) throws {
        guard totalGroup.canAdd(member.credential.referenceId) else {
            throw SenderGroupError.unsupported
        }
        try pendingState.stageAdd(member: member)

    }

    public func stageDelete(member: C) throws {
        let epoch = try validDelete(member: member)
        try pendingState.stageDelete(member: member, epoch: epoch)
    }

    public func stageNewLocalKeyMaterial() throws {

    }

    public func receive(ciphertext: Data, from: C) throws -> DiMLS.DecryptOutput {
        throw SenderGroupError.notImplemented
    }

    public func inFlightFor(remote: C) throws -> [Data] {
        throw SenderGroupError.notImplemented
    }

    static func create(
        diGroupId: Data?,
        myCredential: C
    ) throws -> Self {
        try .init(
            myCredential: myCredential,
            totalGroup: .init(
                diGroupId: diGroupId
                    ?? SymmetricKey(
                        size: .bits256
                    ).dataRepresentation,
                members: .init([myCredential.referenceId]),
                removed: [:]
            ),
            remoteStates: [:],
            pendingState: .create(),
            sendingState: .group(
                try M.SenderGroup
                    .create(myCredential: myCredential.encoded, adding: []).0
            )
        )
    }

    public static func create(
        receivedGroup: ProtoWelcomeOutput<M>,
        keyPackages: [ReferenceID: Data],
        //        diMlsWelcome: DiPrototypeWelcome
    ) throws -> Self {
        let (myCredential, sender, recipients) = try M.ReceiveGroup
            .createBundleFrom(receivedGroup: receivedGroup.groupArchive)

        //TODO: GER-1264 we need to pass in the premanently removed members
        let totalGroup = try (Array(recipients) + [myCredential])
            .map { try C(encoded: $0).referenceId }

        let senderCredential = try C(encoded: sender)
        return try .init(
            myCredential: try .init(encoded: myCredential),
            totalGroup: .init(
                diWelcome: receivedGroup.diWelcome,
                members: .init(
                    receivedGroup.groupArchive
                        .recipients + [receivedGroup.groupArchive.sender]
                )
            ),
            // .init(archive: diMlsWelcome.context),
            remoteStates: [
                senderCredential.referenceId: try .init(receiveGroup: receivedGroup.groupArchive)
            ],
            pendingState: .create(),
            sendingState: .queued(keyPackages)
        )
    }

    public func encrypt(
        plaintext: Data,
        authenticating: Data
    ) throws -> DiMLS.PrivateMessage<C> {
        let commitEffect = try commitIfNecessary()

        let encrypted = try lazySendingGroup().encrypt(
            plaintext: plaintext,
            authenticating: authenticating,
        )

        return .init(
            body: encrypted,
            epoch: try lazySendingGroup().currentEpoch(),
            sender: myCredential,
            addressees: try lazySendingGroup().recipients()
                .map { try .init(encoded: $0) }
        )
    }

    public func stapledEncrypt(
        plaintext: Data
    ) throws -> DiMLS.PrivateMessage<C> {
        let commitEffect = try commitIfNecessary()

        //encrypt with the current ratchet tree
        throw SenderGroupError.notImplemented
    }
}

extension DiMLSPrototype.Group: Archivable {
    public struct Archive: Sendable, Codable {
        let myCredential: Data
        let totalGroup: DiGroupContext.Archive
        let remoteStates: [ReferenceID: RemoteState.Archive]
        let pendingState: PendingState.Archive
        let sendingGroup: SendingState.Archive
    }

    public var archive: Archive {
        get throws {
            .init(
                myCredential: myCredential.encoded,
                totalGroup: totalGroup.archive,
                remoteStates: remoteStates.mapValues(\.archive),
                pendingState: try pendingState.archive,
                sendingGroup: try sendingState.archive
            )
        }
    }
}

extension DiMLSPrototype.Group {
    ///returns the last known epoch of the member to be removed
    private func validDelete(member: C) throws -> UInt64 {
        guard let remoteState = remoteStates[member.referenceId] else {
            throw SenderGroupError.notCurrentMember
        }

        //could dedupe with pendingFollowOps, or defer to commit creation
        return try (remoteState.epochs.last?.epochCounter).tryUnwrap
    }

    //should return a result
    private func commitIfNecessary() throws -> CommitEffect? {
        guard pendingState.commitNeeded else {
            return nil
        }
        return try commit()
    }

    private func commit() throws -> CommitEffect {
        assert(pendingState.commitNeeded)

        let input = try prepareCommit()

        return try commit(input: input)
    }

    private func prepareCommit() throws -> CommitInput {
        var result = CommitInput()
        //first follow remote ops
        //TODO

        //then perform own actions if not redundant
        for action in pendingState.pendingLocalOps {
            result.proposals.insert(action.value)
        }

        //inject causal dependency if needed
        //TODO

        //broadcast new keys if necessary
        //TODO

        return result
    }

    private func commit(input: CommitInput) throws -> CommitEffect {
        var newRemotes: [DiMLS.CredentialedKeyPackage<C>] = []

        //modify group
        for action in input.proposals {
            switch action {
            case .add(let credentialKeyPackage):
                newRemotes.append(credentialKeyPackage)
            case .delete(let credential, at: let epoch):
                throw SenderGroupError.notImplemented
            }
        }

        let (commitMessage, welcome) = try lazySendingGroup().commit(
            input: input.basicInput,
            authenticating: .init()
        )

        //load the new commit in each remote group
        //        let commitMessage = try commitOutput.commitMessage.toBytes()

        let newEpoch = try lazySendingGroup().currentEpoch()
        for remote in remoteStates.values {
            remote
                .newLocal(
                    commit: .commit(
                        .init(
                            wireFormat: .init(
                                mlsCommit: commitMessage,
                                //todo: propose new leaf node
                                proposal: .init()
                            ),
                            //todo: symmetric header key data
                            headerKeyData: .init(),
                            epoch: newEpoch
                        )
                    )
                )
        }

        if !newRemotes.isEmpty {
            let welcome = try (welcome.tryUnwrap)

            for newRemote in newRemotes {
                let referenceId = newRemote.credential.referenceId

                guard remoteStates[referenceId] == nil else {
                    throw SenderGroupError.duplicateMember
                }

                let diWelcome = DiPrototypeWelcome(
                    diGroupContext: totalGroup.archive,
                    mlsWelcome: welcome,
                    recipientInitKeyData:
                        try M.initKeyDataFrom(keyPackage: newRemote.keyPackage),
                    recipientInfo: referenceId,
                    epoch: newEpoch
                )

                remoteStates[referenceId] = .new(diWelcome: diWelcome)
            }
        }

        return .init(
            didIntroduceNewPubKey: input.newSenderLeafNode,
            localOps: [],
            followOps: [],
            dependencies: [:]
        )
    }

    private func currentEpochEncrypt(message: Data, authenticating: Data) throws -> Data {
        try lazySendingGroup().encrypt(plaintext: message, authenticating: authenticating)
    }
}
