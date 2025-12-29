//
//  MLSClientWrapper.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 10/28/25.
//

import Crypto
import Foundation

//package mls-rs client object with (managed) injected dependencies,
struct MLSClientWrapper {
    let clientId: Data
    let mlsClient: ClientFfi
    let managedStore: ManagedClientStore
    let secretSigningKeyData: Data

    //create new
    static func create(
        clientId: Data,
        identityProvider: IdentityProviderProtocol
    ) throws -> Self {
        try self.init(
            archive: .init(newClientId: clientId),
            keyPackages: [:],
            groupState: nil,
            identityProvider: identityProvider
        )
    }

    init(
        archive: Archive,
        keyPackages: PrivateKeyPackageArchive,
        groupState: ManagedGroupStateStore.Archive?,
        identityProvider: IdentityProviderProtocol
    ) throws {
        self.clientId = archive.clientId

        self.managedStore = .init(
            archive: .init(
                keyPackages: keyPackages,
                preSharedKey: .init()
            ),
            groupArchive: groupState
        )

        let config = ClientConfigFfi(
            clientKeypackageStorage: managedStore.keyPackages,
            groupStateStorage: managedStore.groupStore,
            identityProviderStorage: identityProvider,
            preSharedKeyStorage: managedStore.preSharedKey,
            useRatchetTreeExtension: true
        )

        self.secretSigningKeyData = archive.secretSigningKeyData
        self.mlsClient = .init(
            id: archive.clientId,
            signatureKeypair: try .init(
                curve25519PrivateKeyBytes: archive.secretSigningKeyData
            ),
            clientConfig: config
        )
    }

    struct Archive: Codable, Sendable {
        let suite: SessionEncryptionSuites
        let clientId: Data
        let secretSigningKeyData: Data

        init(newClientId: Data) {
            suite = .mlsCurve25519ChaChaPoly
            clientId = newClientId
            secretSigningKeyData = Curve25519.Signing.PrivateKey().rawRepresentation
        }

        init(
            suite: SessionEncryptionSuites,
            clientId: Data,
            secretSigningKeyData: Data,
        ) {
            self.suite = suite
            self.clientId = clientId
            self.secretSigningKeyData = secretSigningKeyData
        }
    }

    func generateKeyPackageMessage() throws -> (id: Data, messageData: Data) {
        managedStore.keyPackages.startDivert()

        let message = try mlsClient.generateKeyPackageMessage()

        let id = try managedStore.keyPackages.stopDivert().first
            .tryUnwrap(MLSWrapperError.missingKeyPackage)

        return (id, try message.toBytes())
    }

    var archive: Archive {
        .init(
            suite: .mlsCurve25519ChaChaPoly,
            clientId: clientId,
            secretSigningKeyData: secretSigningKeyData,
        )
    }

    var keyPackageArchive: PrivateKeyPackageArchive {
        managedStore.keyPackages.archive
    }
}
