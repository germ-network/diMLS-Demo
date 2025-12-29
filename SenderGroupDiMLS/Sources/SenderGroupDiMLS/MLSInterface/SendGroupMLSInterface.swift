//
//  SendGroupMLSInterface.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 12/14/25.
//

import DiMLS
import Foundation

///Define out a family of interfaces to abstract out the MLS implementation
///Only basic credentials and doesn't need to understand the higher credential system

public protocol SendGroupMLSInterface {
    associatedtype Invitation: SendGroupInvitation where Invitation.ReceiveGroup == ReceiveGroup
    associatedtype SenderGroup: SenderGroupInterface
    associatedtype ReceiveGroup: ReceiveGroupInterface
}

public protocol SendGroupInvitation {
    associatedtype ReceiveGroup: ReceiveGroupInterface
    associatedtype Archive: Sendable

    init(archive: Archive) throws
    var archive: Archive { get }

    static func create(credential: Data) throws -> Archive

    var currentKeyPackage:
        (
            keyPackageId: DiMLS.KeyPackageId,
            keyPackageMessage: Data
        )
    { get throws }

    func initDecrypt(
        cipherText: Data,
        encapsulatedKey: Data,
        context: Data
    ) throws -> (DiMLS.KeyPackageId, Data)

    //the invitation creates a receive group (our end of a send group)
    //but the parent needs to sort out if this is a new group bundle or
    //an existing bundle
    func process(
        welcome: Data,
        keyPackageId: DiMLS.KeyPackageId?
    ) throws -> (DiMLS.KeyPackageId, ReceiveGroup.Archive)
}

//Simplified set of operations
public protocol SenderGroupInterface {
    associatedtype Archive: Sendable
    init(archive: Archive) throws
    var archive: Archive { get throws }
    static func create(myCredential: Data) throws -> Archive

    // application messages only
    func encrypt(
        plaintext: Data,
        authenticating: Data
    ) throws -> Data

    func commit(
        input: BasicMLSCommitInput,
        authenticating: Data
    ) throws -> (commitMessage: Data, welcome: Data?)

    //state
    func currentEpoch() -> UInt64
    func recipients() throws -> [Data]
}

extension SenderGroupInterface {
    init?(archive: Archive?) throws {
        guard let archive else { return nil }
        try self.init(archive: archive)
    }
}

public protocol ReceiveGroupInterface {
    associatedtype Archive: Sendable
    init(archive: Archive) throws
    var archive: Archive { get throws }

    static func createBundleFrom(
        receivedGroup: Archive,
        diMlsWelcome: DiMLS.Welcome
    ) throws -> (
        myCredential: Data,
        sender: Data,
        recipients: Set<DiMLS.ReferenceID>
    )
}
