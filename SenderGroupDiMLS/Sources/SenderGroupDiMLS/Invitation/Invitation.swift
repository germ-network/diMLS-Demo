//
//  Invitation.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 11/30/25.
//

import Crypto
import DiMLS
import Foundation

public final class SenderInvitation<C: DiMLSCredential, M: SendGroupMLSInterface> {
    //keep the archive and restore as necessary
    let mlsInvitation: M.Invitation

    public static func create(credential: C) throws -> Self {
        try .init(
            mlsInvitation: try M.Invitation.create(credential: credential.encoded)
        )
    }

    private init(
        mlsInvitation: M.Invitation.Archive
    ) throws {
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

extension SenderInvitation: Archivable {
    public struct Archive: Codable, Sendable {
        let mlsInvitation: M.Invitation.Archive
    }

    public convenience init(archive: Archive) throws {
        try self.init(
            mlsInvitation: archive.mlsInvitation
        )
    }

    public var archive: Archive {
        get throws {
            .init(
                mlsInvitation: try mlsInvitation.archive
            )
        }
    }
}

extension SenderInvitation: DiMLS.DiInvitation {
    public typealias Credential = C
    //    public typealias Group = SenderGroup<C, M>

    public var currentKeyPackage: (keyPackageId: Data, keyPackageMessage: Data) {
        get throws {
            try mlsInvitation.currentKeyPackage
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
        WelcomeOutput<M>
    ) {
        let (keyPackageId, groupArchive, sender, recipients) = try mlsInvitation.process(
            welcome: mlsWelcome, keyPackageId: nil)

        return (
            keyPackageId,
            .init(
                groupArchive: groupArchive,
                sender: sender,
                recipients: recipients
            )
        )
    }
}
