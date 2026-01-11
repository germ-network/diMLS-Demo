//
//  Group.swift
//  DiMLS
//
//  Created by Mark @ Germ on 11/24/25.
//

import Foundation

//higher level abstraction for the Local /
extension DiMLS {
    public protocol DiGroup: Actor, Archivable {
        associatedtype Credential: DiMLSCredential

        //State Types
        associatedtype Receiver: ReceiveChannel
        associatedtype Sender: SendChannel

        associatedtype WelcomeOutput: WelcomeOutputInterface

        //Archivable
        var archive: Archive { get throws }

        //associated State
        //mutable object

        var totalGroup: DiGroupState<Credential> { get }
        var receivers: [ReferenceID: Receiver] { get }
        var pendingState: PendingState<Credential> { get }
        var lazySender: LazySendChannel<Sender> { get set }

        func stageAdd(member: DiMLS.CredentialedKeyPackage<Credential>) throws
        func received(welcome: WelcomeOutput) throws

        //Deprecate:
        ///DiGgroup Operations
        //        associatedtype RemoteState: RemoteStateInterface
        //        var remoteStates: [ReferenceID: RemoteState] { get }

        //Local mutations only have meaning when I broadcast them into the world
        //        func stageAdd(member: DiMLS.CredentialedKeyPackage<Credential>) throws
        //        func stageDelete(member: Credential) throws
        //        //application should drive if new key material is needed
        //        func stageNewLocalKeyMaterial() throws

        ///DiGroup 1:1 Control Plane
        ///expect sender crendential implicit in assigned transport path
        //        func receive(ciphertext: Data, from: Credential) throws -> DiMLS.DecryptOutput

        //let the application get and resend unack'd commits
        //TODO: attach metadata to the result like an epoch no
        //        func inFlightFor(remote: Credential) throws -> [Data]

        //Application messages
        //this will commit any pending changes
        //TODO: also report state changes
        //for now, authenticated data is included in the output
        //(because MLS does in the PrivateMessage format)
        //returns private message and recipients
        //        func encrypt(plaintext: Data, authenticating: Data) throws
        //            -> DiMLS.PrivateMessage<Credential>
        //        func stapledEncrypt(plaintext: Data) throws
        //            -> DiMLS.PrivateMessage<Credential>

        //process incoming, which may be an application message, commit
        //or a welcome to another user's send group

    }
}

extension DiMLS.DiGroup {
    public typealias CredentialKeyPackageFetcher = (Credential) async throws -> Data
    public typealias ReferenceIdKeyPackageFetcher = (
        DiMLS.ReferenceID
    ) async throws -> Data

    public func setupChannel(
        credentialFetcher: @escaping CredentialKeyPackageFetcher,
        referenceIdFetcher: @escaping ReferenceIdKeyPackageFetcher
    ) async throws {
        guard case .queued = lazySender else {
            if case .creating(let task) = lazySender {
                try await task.value
            }
            return
        }
        let task = Task {
            try await createSendGroup(
                credentialFetcher: credentialFetcher,
                referenceIdFetcher: referenceIdFetcher
            )
        }
        lazySender = .creating(task)
        try await task
    }

    private func createSendGroup(
        credentialFetcher: CredentialKeyPackageFetcher,
        referenceIdFetcher: ReferenceIdKeyPackageFetcher
    ) async throws -> Sender.Archive {
        //capture a snapshot of what the group needs
        let members = totalGroup.membershipForSenderCreation

        throw DiMLSError.notImplemented
    }

    public func encryptWithCommits(
        plaintext: Data,
        authenticating: Data,
        staplingCommit: Bool
    ) throws -> [(Credential, DiMLS.EncryptOutput)] {
        let sendGroup = try lazySender.readyChannel

        //commit if necessary
        let commitEffect = try commitIfNecessary()

        throw DiMLSError.notImplemented
    }

    private func commitIfNecessary() throws -> DiMLS.CommitEffect<Credential>? {
        guard pendingState.commitNeeded else {
            return nil
        }

        let input = try prepareCommit()

        throw DiMLSError.notImplemented
    }

    private func prepareCommit() throws -> DiMLS.CommitInput<Credential> {
        var result = DiMLS.CommitInput<Credential>()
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
}

//(Deprecate) full-featured compound api's
extension DiMLS.DiGroup {
    //    public func encryptWithCommits(
    //        plaintext: Data,
    //        authenticating: Data,
    //        staplingCommit: Bool
    //    ) throws -> [(Credential, DiMLS.EncryptOutput)] {
    //        //use the ratchet tree
    //        let privateMessage = try encrypt(
    //            plaintext: plaintext,
    //            authenticating: authenticating
    //        )
    //
    //        return try privateMessage.addressees.map { credential in
    //            guard let remoteState = remoteStates[credential.referenceId] else {
    //                throw DiMLSError.missingRemoteState
    //            }
    //
    //            return (
    //                credential,
    //                try remoteState.package(
    //                    privateMessage: privateMessage.body,
    //                    epoch: privateMessage.epoch,
    //                    staplingCommit: staplingCommit
    //                )
    //            )
    //        }
    //    }

    //    public func received(welcome: WelcomeOutput) throws {
    //        guard welcome.diGroupId == totalGroup.diGroupId else {
    //            throw DiMLSError.mismatchedGroupId
    //        }
    //
    //        let senderReferenceId = try welcome.senderReferenceId
    //
    //        //is this a member of the group?
    //        if totalGroup.members.contains(senderReferenceId) {
    //            try expectedMember(welcome: welcome)
    //        } else {
    //            try newMember(welcome: welcome)
    //        }
    //
    //        //is this a
    //    }

    private func newMember(welcome: WelcomeOutput) throws {
        let senderReferenceId = try welcome.senderReferenceId
        assert(!totalGroup.members.keys.contains(senderReferenceId))

        guard totalGroup.canAdd(try welcome.senderReferenceId) == nil else {
            throw DiMLSError.duplicateSendGroup
        }
        throw DiMLSError.notImplemented
    }

    //    private func expectedMember(welcome: WelcomeOutput) throws {
    //        let senderReferenceId = try welcome.senderReferenceId
    //        assert(totalGroup.members.contains(senderReferenceId))
    //
    //        //where do I process this new welcome?
    //        //do I already have a sendgroup for this sender?
    //        if let remoteState = remoteStates[senderReferenceId] {
    //            guard !remoteState.receivedWelcome else {
    //                throw DiMLSError.duplicateSendGroup
    //            }
    //            //can setup the remoteSTate
    //        } else {
    //
    //        }
    //    }
}

//we have a generic (Credential) and a non-generic and could simplify them
public enum DiMLSOperations<C: DiMLSCredential>: Sendable {
    case add(DiMLS.CredentialedKeyPackage<C>)

    public init(archive: Archive) throws {
        switch archive {
        case .add(let archive):
            self = .add(try .init(archive: archive))
        }
    }

    public var description: String {
        switch self {
        case .add(let c):
            "add \(c)"
        }
    }
}

extension DiMLSOperations: Hashable {}

extension DiMLSOperations: Archivable {
    public enum Archive: Codable, Sendable {
        case add(DiMLS.CredentialedKeyPackage<C>.Archive)
    }

    public var archive: Archive {
        get throws {
            switch self {
            case .add(let credentialedKeyPackage):
                .add(credentialedKeyPackage.archive)
            }
        }
    }
}
