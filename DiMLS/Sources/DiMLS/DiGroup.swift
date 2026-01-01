//
//  Group.swift
//  DiMLS
//
//  Created by Mark @ Germ on 11/24/25.
//

import Foundation

//higher level abstraction for the Local /
extension DiMLS {
    public protocol DiGroup: Actor {
        associatedtype Credential: DiMLSCredential
        associatedtype Archive: Sendable
        associatedtype ReceiveGroupArchive

        associatedtype ControlMessage: DiControlMessage

        init(archive: Archive) throws
        var archive: Archive { get throws }

        ///State
        ///view of the total group membership, using the reference id
        ///Next outgoing message should align local state (internal)
        ///with observed total state
        //        var totalGroup: TotalGroup { get }
        var totalCount: Int { get }

        ///DiGgroup Operations
        ///create an empty group with myself
        static func create(
            diGroupId: Data?,
            myCredential: Credential
        ) throws -> Self

        //bootstrap a bundle from a received group
        static func create(
            receivedGroup: ReceiveGroupArchive,
            keyPackages: [ReferenceID: Data],
            diMlsWelcome: ControlMessage.Welcome
        ) throws -> Self

        //Local mutations only have meaning when I broadcast them into the world
        func stageAdd(member: DiMLS.CredentialedKeyPackage<Credential>) throws
        func stageDelete(member: Credential) throws
        //application should drive if new key material is needed
        func stageNewLocalKeyMaterial() throws

        ///DiGroup 1:1 Control Plane
        ///expect sender crendential implicit in assigned transport path
        func receive(ciphertext: Data, from: Credential) throws -> DiMLS.DecryptOutput

        //let the application get and resend unack'd commits
        //TODO: attach metadata to the result like an epoch no
        func inFlightFor(remote: Credential) throws -> [Data]

        //Application messages
        //this will commit any pending changes
        //TODO: also report state changes
        //for now, authenticated data is included in the output
        //(because MLS does in the PrivateMessage format)
        //returns private message and recipients
        func encrypt(plaintext: Data, authenticating: Data) throws
            -> DiMLS.PrivateMessage<Credential>
        func stapledEncrypt(plaintext: Data) throws
            -> DiMLS.PrivateMessage<Credential>

        //this returns needed commits from me but can also pull up needed
        //dependent commits
        func necessaryCommits(
            recipient: DiMLS.ReferenceID,
            messageEpoch: UInt64
        ) throws -> [ControlMessage]

        //process incoming, which may be an application message, commit
        //or a welcome to another user's send group
    }
}

//full-featured compound api's
extension DiMLS.DiGroup {
    public func encryptWithCommits(
        plaintext: Data,
        authenticating: Data
    ) throws -> DiMLS.EncryptOutput<Credential, ControlMessage> {
        let privateMessage = try encrypt(
            plaintext: plaintext,
            authenticating: authenticating
        )

        var recipientMap = [Credential: [ControlMessage]]()
        for recipient in privateMessage.addressees {
            assert(recipientMap[recipient] == nil)
            recipientMap[recipient] = try necessaryCommits(
                recipient: recipient.referenceId,
                messageEpoch: privateMessage.epoch
            )
        }

        return .init(
            privateMessage: privateMessage.body,
            recipients: recipientMap
        )
    }
}

//we have a generic (Credential) and a non-generic and could simplify them
public enum DiMLSOperations<C: DiMLSCredential>: Sendable {
    case add(DiMLS.CredentialedKeyPackage<C>)
    case delete(C, at: UInt64)

    public init(archive: Archive) throws {
        switch archive {
        case .add(let archive):
            self = .add(try .init(archive: archive))
        case .delete(let data, let at):
            self = .delete(try .init(encoded: data), at: at)
        }
    }

    public var description: String {
        switch self {
        case .add(let c):
            "add \(c)"
        case .delete(let c, let at):
            "delete \(c) at \(at)"
        }
    }
}

extension DiMLSOperations: Hashable {}

extension DiMLSOperations: Archivable {
    public enum Archive: Codable, Sendable {
        case add(DiMLS.CredentialedKeyPackage<C>.Archive)
        case delete(Data, at: UInt64)
    }

    public var archive: Archive {
        get throws {
            switch self {
            case .add(let credentialedKeyPackage):
                .add(credentialedKeyPackage.archive)
            case .delete(let c, let at):
                .delete(c.encoded, at: at)
            }
        }
    }
}
