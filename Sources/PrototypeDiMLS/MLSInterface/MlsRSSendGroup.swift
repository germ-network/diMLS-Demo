//
//  MlsRSSendGroup.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 12/15/25.
//

import Crypto
import DistributedMLS
import Foundation

public enum MlsRsSendGroup: MLSInterface {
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
    ) throws -> CombinedHPKE {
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
        return .init(
            cipherText: encrypted,
            encapsulatedKey: sender.encapsulatedKey
        )

    }

    public static func initDecrypt(
        combinedHPKE: CombinedHPKE,
        privateKeyData: Data,
        context: Data
    ) throws -> Data {
        var hpkeRecipient = try HPKE.Recipient(
            privateKey: HPKEPrivateKey(rawRepresentation: privateKeyData),
            ciphersuite: hpkeSuiteName,
            info: context,
            encapsulatedKey: combinedHPKE.encapsulatedKey
        )

        return try hpkeRecipient.open(combinedHPKE.cipherText)
    }

    public static func parse(wireFormat: Data) throws -> MessageFfi {
        try .init(bytes: wireFormat)
    }
}

public final class MlsRsReceiveGroup: ReceiveGroupInterface {
    let client: MLSClientWrapper
    let group: GroupFfi

    public var groupId: Data {
        group.groupId()
    }

    public struct Archive: ReceiveGroupArchive {
        let client: MLSClientWrapper.Archive
        let mlsGroup: ManagedGroupStore.Archive
        //this is encoded in the above but is opaque to us, helpful to have
        public let recipients: Set<Data>
        public let sender: Data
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

    public func apply(commit: MessageFfi, covering: [MessageFfi]) throws -> [Data] {
        assert(
            commit.privateMessageContentType()
                == PrivateMessageContentType
                .commit.rawValue)
        for proposal in covering {
            assert(
                proposal.privateMessageContentType()
                    == PrivateMessageContentType
                    .proposal.rawValue)
        }

        for proposal in covering {
            let result = try group.processIncomingMessage(message: proposal)
        }

        //in prod, we'll unwind the state if it throws
        let result = try group.processIncomingMessage(message: commit)

        guard
            case .commit(
                let committer,
                let effect,
                let authenticatedData
            ) = result
        else {
            throw PrototypeDiGroupError.generic("incorrect commit effect")
        }
        guard
            try committer
                .basicCredential().tryUnwrap
                == assignedSender
                .basicCredential().tryUnwrap
        else {
            throw PrototypeDiGroupError.generic("not from sender")
        }
        guard case .newEpoch(let appliedProposals, let unusedProposals) = effect else {
            throw PrototypeDiGroupError.generic("unexpected commit effect")
        }
        let added = try appliedProposals.compactMap { proposal in
            switch proposal {
            case .add(let keyPackageFfi):
                return
                    keyPackageFfi
                    .getLeafNodeSigningIdentity()
                    .basicCredential()
            case .update(let new, let senderIndex):
                throw PrototypeDiGroupError.unsupported
            case .psk:
                return nil
            case .remove(let uInt32):
                throw PrototypeDiGroupError.unsupported
            }
        }

        return added
    }

    public func decrypt(appMessage: MessageFfi) throws -> DiMLS.AppPlaintext {
        assert(
            appMessage.privateMessageContentType()
                == PrivateMessageContentType
                .application.rawValue)

        let result = try group.processIncomingMessage(message: appMessage)

        guard case .applicationMessage(let sender, let data, let authenticatedData) = result else {
            throw PrototypeDiGroupError.generic("incorrect decrypt type")
        }

        //should only be from the sender
        //this really should actually check the index
        guard
            try assignedSender
                .basicCredential().tryUnwrap
                == sender
                .basicCredential()
        else {
            throw PrototypeDiGroupError.generic("not assigned sender")
        }

        return .init(
            application: data,
            authenticating: authenticatedData,
            sender: try sender.basicCredential().tryUnwrap
        )
    }

    var assignedSender: SigningIdentityFfi {
        get throws {
            try group.memberAtIndex(index: 0)
                .tryUnwrap
                .getSigningIdentity()
        }
    }

    public func exportDependencyKey(diGroupContext: Data) throws -> Data {
        try group.exportDependencyKey(diGroupContext: diGroupContext).dataRepresentation
    }

    public var epoch: DiMLS.EpochID {
        group.currentEpoch()
    }
}

extension GroupFfi {
    var sender: Data {
        get throws {
            try (memberAtIndex(index: 0)?.getSigningIdentity().basicCredential()).tryUnwrap
        }
    }
}
