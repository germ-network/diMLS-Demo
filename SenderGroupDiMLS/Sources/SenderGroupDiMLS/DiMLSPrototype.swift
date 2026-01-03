//
//  Group.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 11/25/25.
//

import DiMLS
import Foundation
import os

public actor DiMLSPrototype<C: DiMLSCredential, M: SendGroupMLSInterface> {
    //may have other invitations but always need a primary one
    public var credential: C
    var mainInvitation: SenderInvitation<C, M>

    public init(archive: Archive) throws {
        self.init(
            credential: try .init(encoded: archive.credential),
            mainInvitation: try .init(archive: archive.mainInvitation)
        )
    }

    private init(
        credential: C,
        mainInvitation: SenderInvitation<C, M>
    ) {
        self.credential = credential
        self.mainInvitation = mainInvitation
    }
}

extension DiMLSPrototype: DiMLS.Client {
    public typealias Invitation = SenderInvitation<C, M>

    static public func create(credential: C) throws -> Self {
        .init(
            credential: credential,
            mainInvitation: try .create(credential: credential)
        )
    }

    public var currentKeyPackage:
        (
            keyPackageId: Data,
            keyPackage: DiMLS.CredentialedKeyPackage<C>
        )
    {
        get throws {
            let (keyPackageId, keyPackage) = try mainInvitation.currentKeyPackage

            return (
                keyPackageId,
                .init(credential: credential, keyPackage: keyPackage)
            )
        }
    }

    public func createGroup(diGroupId: Data? = nil) throws -> Group {
        try .create(diGroupId: diGroupId, myCredential: credential)
    }

    public func create(
        receivedGroup: WelcomeOutput<M>,
        keyPackages: [DiMLS.ReferenceID: Data],
        diMlsWelcome: DiPrototypeWelcome
    ) throws -> Group {
        try .create(
            receivedGroup: receivedGroup,
            keyPackages: keyPackages,
            diMlsWelcome: diMlsWelcome
        )
    }

    public func process(diWelcome: DiPrototypeWelcome, keyPackageId: DiMLS.KeyPackageId?) throws
        -> (
            DiMLS.KeyPackageId,
            WelcomeOutput<M>
        )
    {
        try mainInvitation
            .process(
                mlsWelcome: diWelcome.transmit.mlsWelcome,
                keyPackageId: keyPackageId
            )
    }
}

extension DiMLSPrototype: Archivable {
    public struct Archive: Sendable, Codable {
        let credential: Data
        let mainInvitation: Invitation.Archive
    }

    public var archive: Archive {
        get throws {
            .init(
                credential: credential.encoded,
                mainInvitation: try mainInvitation.archive
            )
        }
    }
}
