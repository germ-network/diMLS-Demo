//
//  Group.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 11/25/25.
//

import DistributedMLS
import Foundation
import SwiftCBOR
import os

public actor DiMLSPrototype<C: DiMLSCredential, M: MLSInterface> {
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
        receivedGroup: Group.ProtoWelcomeOutput,
        keyPackages: [DiMLS.ReferenceID: Data],
    ) throws -> Group {
        try .create(
            receivedGroup: receivedGroup,
            keyPackages: keyPackages,
        )
    }

    public func process(
        wireWelcome: Data,
        keyPackageId: DiMLS.KeyPackageId?,
        knownDependencies: [DiMLS.KeyedDependency]
    ) throws -> (DiMLS.KeyPackageId, Group.ProtoWelcomeOutput) {
        //header decrypt
        let (keyPackageId, headerDecrypted) = try initDecrypt(
            headerEncrypted: wireWelcome,
            keyPackageId: keyPackageId
        )

        let (controlMessage, appMessage) = try StapledMessage.process(
            headerDecrypted: headerDecrypted
        )

        guard case .welcome(let diWelcome) = controlMessage else {
            throw PrototypeDiGroupError.generic("unexpected")
        }
        //how to handle the commit?

        //prototype shadow of reading the psk id's from the welcome so we
        //can preload the corresponding psk
        let keyedDependency: DiMLS.KeyedDependency? = try {
            guard let dependency = diWelcome.dependency else {
                return nil
            }
            return
                try knownDependencies
                .filter { $0.dependency == dependency }
                .first
                .tryUnwrap
        }()

        let (_keyPackageId, groupArchive, epoch, dependencyKey, headerKey) =
            try mainInvitation
            .process(
                mlsWelcome: diWelcome.mlsWelcome,
                keyPackageId: keyPackageId,
                //use the groupId as context
                diGroupContext: diWelcome.diGroupId,
                keyedDependency: keyedDependency
            )
        assert(_keyPackageId == keyPackageId)

        let nextDependency: DiMLS.KeyedDependency? = try {
            //if this welcome is not dependent on an add, it is the basis for
            //a dependency
            guard diWelcome.dependency == nil else {
                return nil
            }

            let senderCredential = try Credential(encoded: groupArchive.sender)

            return .init(
                dependency: .init(
                    pskSource: senderCredential.referenceId,
                    epoch: epoch
                ),
                keyData: dependencyKey
            )
        }()

        let sender = try Credential(encoded: groupArchive.sender)
        return (
            keyPackageId,
            .init(
                diWelcome: diWelcome,
                sender: sender,
                groupArchive: .init(
                    referenceId: sender.referenceId,
                    mlsGroup: groupArchive,
                    headerKeys: [.init(epoch: epoch, keyData: headerKey)]
                ),
                welcomeEpoch: epoch,
                appPrivateMessage: appMessage,
                keyedDependency: nextDependency
            )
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
