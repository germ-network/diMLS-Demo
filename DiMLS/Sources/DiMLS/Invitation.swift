//
//  Invitation.swift
//  DiMLS
//
//  Created by Mark @ Germ on 12/8/25.
//

import Foundation

///An invitation is a logical entity that can be added to DiGroups

extension DiMLS {
    public typealias KeyPackageId = Data
    public protocol Invitation: Actor {
        associatedtype Credential: DiMLSCredential
        //        associatedtype Group: DiMLS.Group where Group.Credential == Credential
        associatedtype ReceiveGroupArchive

        var currentKeyPackage:
            (
                DiMLS.CredentialedKeyPackage<Credential>,
                Data
            )
        { get throws }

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
