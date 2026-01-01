//
//  Client.swift
//  DiMLS
//
//  Created by Mark @ Germ on 12/8/25.
//

import Foundation

extension DiMLS {
    public protocol Client: Actor, Archivable {
        associatedtype Credential: DiMLSCredential
        associatedtype Invitation: DiInvitation where Invitation.Credential == Credential
        associatedtype Group: DiGroup
        where
            Group.Credential == Credential,
            Invitation.ReceiveGroupArchive == Group.ReceiveGroupArchive

        static func create(credential: Credential) throws -> Self

        var archive: Archive { get throws }
        var credential: Credential { get }

        var currentKeyPackage:
            (
                keyPackageId: Data,
                keyPackage: CredentialedKeyPackage<Credential>
            )
        { get throws }

        func createGroup(diGroupId: Data?) throws -> Group

        func create(
            receivedGroup: Group.ReceiveGroupArchive,
            keyPackages: [ReferenceID: Data],
            diMlsWelcome: Group.ControlMessage.Welcome
        ) throws -> Group

        func process(mlsWelcome: Data, keyPackageId: KeyPackageId?) throws -> (
            KeyPackageId,
            Group.ReceiveGroupArchive
        )
    }
}

///An invitation is a logical entity that can be added to DiGroups
extension DiMLS {
    public typealias KeyPackageId = Data
    public protocol DiInvitation: Archivable {
        associatedtype Credential: DiMLSCredential
        associatedtype ReceiveGroupArchive

        var currentKeyPackage: (keyPackageId: Data, keyPackageMessage: Data) { get throws }

        //tries the HPKE init keys in active keyPackaegs
        func initDecrypt(
            cipherText: Data,
            encapsulatedKey: Data,
            context: Data
        ) throws -> (KeyPackageId, Data)

        ///returns an atomic group (archive)
        ///the application determines which DiGroup it should belong to based
        ///on the resulting group's groupId
        func process(mlsWelcome: Data, keyPackageId: KeyPackageId?) throws -> (
            KeyPackageId,
            ReceiveGroupArchive
        )
    }
}

public protocol Archivable {
    associatedtype Archive: Sendable, Codable
    init(archive: Archive) throws

    //helps to define this int he protocol for Actor protocols
    //    var archive: Archive { get throws }
}
