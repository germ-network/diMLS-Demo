//
//  Invitation.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 11/30/25.
//

import Crypto
import DiMLS
import Foundation

public actor SenderInvitation<C: DiMLSCredential, M: SendGroupMLSInterface> {
    //keep the archive and restore as necessary
    let credential: C
    let mlsInvitation: M.Invitation

    public static func create(credential: C) throws -> Self {
        try .init(
            credential: credential,
            mlsInvitation: try M.Invitation.create(credential: credential.encoded)
        )
    }

    private init(
        credential: C,
        mlsInvitation: M.Invitation.Archive
    ) throws {
        self.credential = credential
        self.mlsInvitation = try .init(archive: mlsInvitation)
    }

    struct PrivateKeyPackage: Codable {
        //allow the application to identify which keyPackage was consumed
        //and control keyPackage rotation
        let identifier: DiMLS.KeyPackageId
        //can probably get this from keyPackageData but we have a formatting
        //mismatch
        let publicMessage: Data
        //contains private keys
        let keyPackageData: KeyPackageDataFfi

        //welcome replay prevention
        var consumedGroupIds: Set<Data>

        var curve25519InitKey: Curve25519.KeyAgreement.PrivateKey {
            get throws {
                try .init(rawRepresentation: keyPackageData.initKeyData)
            }
        }
    }
}

extension SenderInvitation: DiMLS.Invitation {
    public typealias Credential = C
    //    public typealias Group = SenderGroup<C, M>

    public var currentKeyPackage:
        (
            DiMLS.CredentialedKeyPackage<C>,
            Data
        )
    {
        get throws {
            let (keyPackageId, keyPackageMessage) = try mlsInvitation.currentKeyPackage

            return (
                .init(
                    credential: credential,
                    keyPackage: keyPackageMessage
                ),
                keyPackageId
            )
        }
    }

    public func initDecrypt(
        cipherText: Data,
        encapsulatedKey: Data,
        context: Data
    ) throws -> (DiMLS.KeyPackageId, Data) {
        try mlsInvitation.initDecrypt(
            cipherText: cipherText,
            encapsulatedKey: encapsulatedKey,
            context: context
        )
    }

    public func process(
        mlsWelcome: Data,
        keyPackageId: DiMLS.KeyPackageId?
    ) throws -> (
        DiMLS.KeyPackageId,
        M.ReceiveGroup.Archive
    ) {
        try mlsInvitation.process(welcome: mlsWelcome, keyPackageId: nil)
    }
}
