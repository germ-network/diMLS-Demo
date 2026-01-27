//
//  MlsRsSendGroupInvitation.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 12/16/25.
//

import Crypto
import DistributedMLS
import Foundation
import os

public final class MlsRsSendGroupInvitation: SendGroupInvitation {
    static let logger = Logger(
        subsystem: "SenderGroupDiMLS",
        category: "MlsRsSendGroupInvitation"
    )
    public typealias ReceiveGroup = MlsRsReceiveGroup
    let clientArchive: MLSClientWrapper.Archive

    var currentKeyPackageId: DiMLS.KeyPackageId
    private var privateKeyPackages: [DiMLS.KeyPackageId: PrivateKeyPackage] = [:]

    init(
        clientArchive: MLSClientWrapper.Archive,
        currentKeyPackageId: DiMLS.KeyPackageId,
        privateKeyPackages: [DiMLS.KeyPackageId: PrivateKeyPackage]
    ) {
        self.clientArchive = clientArchive
        self.currentKeyPackageId = currentKeyPackageId
        self.privateKeyPackages = privateKeyPackages
    }

    public static func create(credential: Data) throws -> Archive {
        let mlsClient = try MLSClientWrapper(
            archive: .init(newClientId: credential),
            keyPackages: [:],
            groupState: nil,
            identityProvider: InvitationIdentityProvider(myClientId: credential)
        )

        let (newKpkgId, messageData) = try mlsClient.generateKeyPackageMessage()
        let newKpkgData = try mlsClient.managedStore.keyPackages
            .get(id: newKpkgId)
            .tryUnwrap

        return .init(
            client: mlsClient.archive,
            currentKeyPackageId: newKpkgId,
            privateKeyPackages: [
                newKpkgId: .init(
                    identifier: newKpkgId,
                    publicMessage: messageData,
                    keyPackageData: newKpkgData,
                    consumedGroupIds: .init()
                )
            ]
        )
    }

    public var currentKeyPackage:
        (
            keyPackageId: DiMLS.KeyPackageId,
            keyPackageMessage: Data
        )
    {
        get throws {
            let privateKeyPackageData = try privateKeyPackages[currentKeyPackageId]
                .tryUnwrap
            assert(currentKeyPackageId == privateKeyPackageData.identifier)

            return (
                currentKeyPackageId,
                privateKeyPackageData.publicMessage,
            )
        }
    }

    public func initDecrypt(
        combinedHPKE: CombinedHPKE,
        context: Data,
        keyPackageId: DiMLS.KeyPackageId?,
    ) throws -> (
        DiMLS.KeyPackageId,
        Data
    ) {
        if let keyPackageId {
            let privateKeyData = try privateKeyPackages[keyPackageId].tryUnwrap
            let plaintext = try MlsRsSendGroup.initDecrypt(
                combinedHPKE: combinedHPKE,
                privateKeyData: privateKeyData.keyPackageData.initKeyData,
                context: context,
            )

            return (keyPackageId, plaintext)
        }

        for (key, value) in privateKeyPackages {
            let plaintext = try? MlsRsSendGroup.initDecrypt(
                combinedHPKE: combinedHPKE,
                privateKeyData: value.keyPackageData.initKeyData,
                context: context
            )

            if let plaintext {
                return (key, plaintext)
            }
        }
        throw PrototypeDiGroupError.decryptFallthrough
    }

    public func process(
        welcome: Data,
        keyPackageId: DiMLS.KeyPackageId?,
        diGroupContext: Data,
        keyedDependencies: [DiMLS.KeyedDependency]
    ) throws -> (
        DiMLS.KeyPackageId,
        MlsRsReceiveGroup.Archive,
        DiMLS.EpochID,
        dependencyKey: Data,
        headerKey: Data
    ) {
        if let keyPackageId {
            let (groupArchive, epoch, dependencyKey, headerKey) = try joinGroup(
                welcome: welcome,
                keyPackageId: keyPackageId,
                privateKeyPackage: try privateKeyPackages[keyPackageId].tryUnwrap,
                diGroupContext: diGroupContext,
                keyedDependencies: keyedDependencies
            )

            return (keyPackageId, groupArchive, epoch, dependencyKey, headerKey)
        } else {
            for (key, value) in privateKeyPackages {
                do {
                    let (groupArchive, epoch, dependencyKey, headerKey) = try joinGroup(
                        welcome: welcome,
                        keyPackageId: key,
                        privateKeyPackage: value,
                        diGroupContext: diGroupContext,
                        keyedDependencies: keyedDependencies
                    )
                    return (key, groupArchive, epoch, dependencyKey, headerKey)
                } catch {
                    Self.logger.notice(
                        "Skipped joining group because \(error.localizedDescription)")
                }
            }
            throw PrototypeDiGroupError.decryptFallthrough
        }
    }

    private func joinGroup(
        welcome: Data,
        keyPackageId: DiMLS.KeyPackageId,
        privateKeyPackage: PrivateKeyPackage,
        diGroupContext: Data,
        keyedDependencies: [DiMLS.KeyedDependency]
    ) throws -> (
        MlsRsReceiveGroup.Archive,
        DiMLS.EpochID,
        dependencyKey: Data,
        headerKey: Data
    ) {
        let client = try MLSClientWrapper(
            archive: clientArchive,
            keyPackages: [keyPackageId: privateKeyPackage.keyPackageData],
            groupState: nil,
            identityProvider: PermissiveIdentityProvider()
        )

        for dependency in keyedDependencies {
            let basicDependency = try BasicMLSCommitInput.IdentifiedPSK(
                keyedDependency: dependency
            )
            try client.managedStore.preSharedKey.insert(
                keyId: basicDependency.id,
                key: basicDependency.key
            )
        }

        let group = try client.mlsClient
            .joinGroup(welcomeMessage: try .init(bytes: welcome))
            .group
        try group.writeToStorage()

        let members = try group.members().map {
            try $0.getSigningIdentity().basicCredential().tryUnwrap
        }

        let sender = try group.sender

        let recipients = Set(members.filter { $0 != sender })
        guard recipients.count + 1 == members.count else {
            throw PrototypeDiGroupError.unsupported
        }

        let archive = MlsRsReceiveGroup.Archive(
            client: clientArchive,
            mlsGroup: .init(
                keyPackages: [keyPackageId: privateKeyPackage.keyPackageData],
                groupState: try client.managedStore.groupStore.groupArchive(),
                preSharedKey: .init()
            ),

            recipients: recipients,
            sender: sender,
        )

        let dependencyKey =
            try group
            .exportDependencyKey(diGroupContext: diGroupContext)

        let headerKey = try group.headerKey(diGroupId: diGroupContext)

        return (
            archive,
            group.currentEpoch(),
            dependencyKey.dataRepresentation,
            headerKey.dataRepresentation
        )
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

        //        var curve25519InitKey: Curve25519.KeyAgreement.PrivateKey {
        //            get throws {
        //                try .init(rawRepresentation: keyPackageData.initKeyData)
        //            }
        //        }
    }
}

extension MlsRsSendGroupInvitation: Archivable {
    public struct Archive: Sendable, Codable {
        let client: MLSClientWrapper.Archive
        let currentKeyPackageId: DiMLS.KeyPackageId
        let privateKeyPackages: [DiMLS.KeyPackageId: PrivateKeyPackage]
    }

    convenience public init(archive: Archive) throws {
        self.init(
            clientArchive: archive.client,
            currentKeyPackageId: archive.currentKeyPackageId,
            privateKeyPackages: archive.privateKeyPackages
        )
    }

    public var archive: Archive {
        .init(
            client: clientArchive,
            currentKeyPackageId: currentKeyPackageId,
            privateKeyPackages: privateKeyPackages
        )
    }
}

extension GroupFfi {
    func exportDependencyKey(diGroupContext: Data) throws -> SymmetricKey {
        try exportKey(
            width: 32,
            label: Data("diMlsPrototype.dependencyExport".utf8),
            context: diGroupContext
        )
    }

    func headerKey(diGroupId: Data) throws -> SymmetricKey {
        try exportKey(
            width: 32,
            label: Data("diMlsPrototype.headerExport".utf8),
            context: diGroupId
        )
    }
}
