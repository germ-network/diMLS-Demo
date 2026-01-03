//
//  MlsRSSendGroup.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 12/15/25.
//

import Crypto
import DiMLS
import Foundation

public enum MlsRsSendGroup: SendGroupMLSInterface {
    public typealias Invitation = MlsRsSendGroupInvitation
    public typealias ReceiveGroup = MlsRsReceiveGroup
    public typealias SenderGroup = SendGroupMLSSender
    static let hpkeSuiteName = HPKE.Ciphersuite.Curve25519_SHA256_ChachaPoly
    typealias HPKEPrivateKey = Curve25519.KeyAgreement.PrivateKey

    public static func initKeyDataFrom(keyPackage: Data) throws -> Data {
        try MessageFfi(bytes: keyPackage)
            .intoKeyPackage()
            .getHpkeInitKey()
    }

    public static func initEncrypt(
        plainText: Data,
        info: Data,
        keyData: Data,
        authenticating: Data
    ) throws -> (encapsulated: Data, ciphertext: Data) {
        var sender = try HPKE.Sender(
            recipientKey: HPKEPrivateKey.PublicKey(
                rawRepresentation: keyData
            ),
            ciphersuite: hpkeSuiteName,
            info: info
        )

        let encrypted = try sender.seal(
            plainText,
            authenticating: authenticating
        )
        return (sender.encapsulatedKey, encrypted)

    }

    public static func initDecrypt(
        cipherText: Data,
        encapsulatedKey: Data,
        privateKeyData: Data,
        context: Data
    ) throws -> Data {
        var hpkeRecipient = try HPKE.Recipient(
            privateKey: HPKEPrivateKey(rawRepresentation: privateKeyData),
            ciphersuite: hpkeSuiteName,
            info: context,
            encapsulatedKey: encapsulatedKey
        )

        return try hpkeRecipient.open(cipherText)
    }
}

public final class MlsRsReceiveGroup: ReceiveGroupInterface {
    let client: MLSClientWrapper
    let group: GroupFfi

    public struct Archive: Sendable {
        let client: MLSClientWrapper.Archive
        let mlsGroup: ManagedGroupStore.Archive
        //this is encoded in the above but is opaque to us
        let recipients: Set<Data>
        let sender: Data
    }

    public init(archive: Archive) throws {
        client = try .init(
            archive: archive.client,
            keyPackages: archive.mlsGroup.keyPackages,
            groupState: archive.mlsGroup.groupState,
            //todo: construct a receive identity provider
            identityProvider: PermissiveIdentityProvider()
        )

        group = try client.mlsClient.loadGroup(groupId: archive.mlsGroup.groupState.groupId)
    }

    public var archive: Archive {
        get throws {
            .init(
                client: client.archive,
                mlsGroup: .init(
                    keyPackages: client.keyPackageArchive,
                    groupState: try client.managedStore.groupStore.groupArchive(),
                    preSharedKey: client.managedStore.preSharedKey.archive()
                ),
                recipients: .init(try recipients()),
                sender: try group.sender
            )
        }
    }

    public func recipients() throws -> [Data] {
        let members = try group.members().map {
            try $0.getSigningIdentity().basicCredential().tryUnwrap
        }
        let recipients = members.filter { $0 != client.clientId }
        assert(recipients.count + 1 == members.count)

        return recipients
    }

    //could also do this with a protocol on archive
    public static func createBundleFrom(receivedGroup: Archive) throws -> (
        myCredential: Data,
        sender: Data,
        recipients: Set<Data>  //credential
    ) {
        (
            receivedGroup.client.clientId,
            receivedGroup.sender,
            receivedGroup.recipients
        )
    }
}

extension GroupFfi {
    var sender: Data {
        get throws {
            try (memberAtIndex(index: 0)?.getSigningIdentity().basicCredential()).tryUnwrap
        }
    }
}
