//
//  SendGroupMLSSender.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 11/26/25.
//

import Crypto
import DistributedMLS
import Foundation
import SwiftCBOR

public final class SendGroupMLSSender {
    let client: Client
    let mlsGroup: GroupFfi
    let identityProvider: SenderIdentityProvider

    //returns the welcome
    public static func create(
        myCredential: Data,
        myReferenceId: Data,
        adding: [Data],
        diGroupContext: Data,
        dependency: DiMLS.KeyedDependency?
    ) throws -> (
        Archive,
        welcome: Data?,
        epoch: UInt64,
        dependency: DiMLS.KeyedDependency
    ) {
        let remoteMembers =
            try adding
            .map {
                try MessageFfi(bytes: $0)
                    .intoKeyPackage()
                    .getLeafNodeSigningIdentity()
                    .basicCredential()
                    .tryUnwrap
            }

        let remoteMemberSet = Set(remoteMembers)
        assert(remoteMemberSet.count == remoteMembers.count)

        let identityProvider = SenderIdentityProvider(
            myCredential: myCredential,
            remoteParties: remoteMemberSet
        )

        let newClient = try Client.create(
            clientId: myCredential,
            identityProvider: identityProvider
        )

        let mlsGroup = try newClient.mlsClient.createGroup(
            groupId: SymmetricKey(size: .bits128).dataRepresentation
        )

        let exportKey = try mlsGroup.exportDependencyKey(diGroupContext: diGroupContext)

        let keyedDependency = DiMLS.KeyedDependency(
            dependency: .init(
                pskSource: myReferenceId,
                epoch: mlsGroup.currentEpoch()
            ),
            keyData: exportKey.dataRepresentation
        )
        if adding.isEmpty {
            try mlsGroup.writeToStorage()
            let groupStorage = try newClient.managedStore.groupArchive()

            return (
                Archive(
                    client: newClient.archive,
                    mlsGroup: groupStorage,
                    recipients: .init()
                ),
                nil,
                mlsGroup.currentEpoch(),
                keyedDependency

            )
        }

        if let dependency {
            try mlsGroup.propose(
                psk: .init(keyedDependency: dependency),
                managedStore: newClient.managedStore.preSharedKey
            )
        }

        let commitOutput = try mlsGroup.addMembers(
            keyPackages: try adding.map { try .init(bytes: $0) }
        )

        assert(commitOutput.welcomeMessage != nil)

        let commitResult = try mlsGroup.processIncomingMessage(message: commitOutput.commitMessage)

        try mlsGroup.writeToStorage()
        let groupStorage = try newClient.managedStore.groupArchive()

        return (
            Archive(
                client: newClient.archive,
                mlsGroup: groupStorage,
                recipients: .init()
            ),
            try commitOutput.welcomeMessage?.toBytes(),
            mlsGroup.currentEpoch(),
            keyedDependency
        )
    }

    init(
        client: Client,
        mlsGroup: GroupFfi,
        identityProvider: SenderIdentityProvider
    ) {
        self.client = client
        self.mlsGroup = mlsGroup
        self.identityProvider = identityProvider
    }
}

extension SendGroupMLSSender {
    class Client {
        let clientId: Data
        let mlsClient: ClientFfi
        let managedStore: ManagedClientStore
        let secretSigningKeyData: Data

        //create new
        static func create(
            clientId: Data,
            identityProvider: IdentityProviderProtocol
        ) throws -> Client {
            try .init(
                archive: .init(newClientId: clientId),
                groupArchive: nil,
                identityProvider: identityProvider
            )
        }

        init(
            archive: Archive,
            groupArchive: ManagedGroupStateStore.Archive?,
            //todo: also PSK's for the group
            identityProvider: IdentityProviderProtocol
        ) throws {
            self.clientId = archive.clientId

            self.managedStore = .init(
                archive: .init(
                    keyPackages: archive.privateKeyPackages,
                    preSharedKey: .init()
                ),
                groupArchive: groupArchive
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

        var archive: Archive {
            .init(
                suite: .mlsCurve25519ChaChaPoly,
                clientId: clientId,
                secretSigningKeyData: secretSigningKeyData,
                privateKeyPackages: managedStore.keyPackages.archive
            )
        }

        struct Archive: Codable {
            let suite: SessionEncryptionSuites
            let clientId: Data
            let secretSigningKeyData: Data
            let privateKeyPackages: PrivateKeyPackageArchive

            init(newClientId: Data) {
                suite = .mlsCurve25519ChaChaPoly
                clientId = newClientId
                secretSigningKeyData = Curve25519.Signing.PrivateKey().rawRepresentation
                privateKeyPackages = [:]
            }

            init(
                suite: SessionEncryptionSuites,
                clientId: Data,
                secretSigningKeyData: Data,
                privateKeyPackages: PrivateKeyPackageArchive
            ) {
                self.suite = suite
                self.clientId = clientId
                self.secretSigningKeyData = secretSigningKeyData
                self.privateKeyPackages = privateKeyPackages
            }
        }
    }
}

extension ContiguousBytes {
    public var dataRepresentation: Data {
        withUnsafeBytes {
            Data(Array($0))
        }
    }
}

public enum SessionEncryptionSuites: UInt8, Codable, Sendable {
    case mlsCurve25519ChaChaPoly = 1
}

extension SendGroupMLSSender: Archivable {
    public convenience init(archive: Archive) throws {
        let identityProvider = SenderIdentityProvider(
            myCredential: archive.client.clientId,
            remoteParties: archive.recipients
        )

        let client = try Client(
            archive: archive.client,
            groupArchive: archive.mlsGroup.groupState,
            identityProvider: identityProvider
        )

        let group = try client.mlsClient
            .loadGroup(groupId: archive.mlsGroup.groupState.groupId)

        self.init(
            client: client,
            mlsGroup: group,
            identityProvider: identityProvider
        )
    }

    public var archive: Archive {
        get throws {
            .init(
                client: client.archive,
                mlsGroup: try client.managedStore.groupArchive(),
                recipients: .init(try recipients())
            )
        }
    }

    public struct Archive: Sendable, Codable {
        let client: Client.Archive
        let mlsGroup: ManagedGroupStore.Archive
        //this is encoded in the above but is opaque to us
        let recipients: Set<Data>
    }
}

extension SendGroupMLSSender: SenderGroupInterface {
    public func commit(
        input: BasicMLSCommitInput,
        authenticating: Data,
    ) throws -> (
        commitMessage: Data,
        coveringProposals: [Data],
        welcome: Data?
    ) {
        let adding = try input.proposals.compactMap(\.adding)
            .map { try MessageFfi(bytes: $0) }
        //add to the identity provider
        for new in adding {
            let keyPackage = try new.intoKeyPackage()

            let basicCredential = try keyPackage.getLeafNodeSigningIdentity().basicCredential()
                .tryUnwrap
            identityProvider.remoteParties.insert(basicCredential)
        }

        let addProposals = try mlsGroup.proposeAddMembers(keyPackages: adding)

        //insert PSK
        for dependency in input.dependencies {
            try mlsGroup.propose(
                psk: dependency,
                managedStore: client.managedStore.preSharedKey
            )
        }

        //update my node if necessary

        let commitOutput = try mlsGroup.commit(authenticatedData: authenticating)

        let commitResult = try mlsGroup.processIncomingMessage(message: commitOutput.commitMessage)

        return (
            try commitOutput.commitMessage.toBytes(),
            try addProposals.map { try $0.toBytes() },
            try commitOutput.welcomeMessage?.toBytes()
        )
    }

    public func encrypt(
        plaintext message: Data,
        authenticating: Data
    ) throws -> Data {
        try mlsGroup
            .encryptApplicationMessage(
                message: message,
                authenticatedData: authenticating,
                //don't propose and message in sender groups
                allowSelfProposals: false
            ).toBytes()
    }

    public var myCredential: Data {
        get throws {
            try mlsGroup.sender
        }
    }

    public func currentEpoch() -> UInt64 {
        mlsGroup.currentEpoch()
    }

    public func recipients() throws -> [Data] {
        let members = try mlsGroup.members().map {
            try $0.getSigningIdentity().basicCredential().tryUnwrap
        }
        let recipients = members.filter { $0 != client.clientId }
        assert(recipients.count + 1 == members.count)

        return recipients
    }

    public func headerKey(diGroupId: Data) throws -> SymmetricKey {
        try mlsGroup.headerKey(diGroupId: diGroupId)
    }

    public func exportDependencyKey(diGroupContext: Data) throws -> Data {
        try mlsGroup
            .exportDependencyKey(
                diGroupContext: diGroupContext
            ).dataRepresentation
    }
}

public struct BasicMLSCommitInput {
    let proposals: Set<BasicMLSOperations>

    //this level doesn't care where it came from, what do I insert
    struct IdentifiedPSK {
        let id: Data
        let key: Data

        init(keyedDependency: DiMLS.KeyedDependency) throws {
            self.id = try mlsEncode(
                externalPskId:
                    .init(
                        keyedDependency.dependency
                            .encode(options: .init())
                    )
            )
            self.key = keyedDependency.keyData
        }
    }
    var dependencies: [IdentifiedPSK]

    var newSenderLeafNode: Bool
}

//flatten DiMLSOperations to Basic Credentials
public enum BasicMLSOperations: Hashable {
    case add(Data)  //keyPackageMessages
    case remove(Data)

    var adding: Data? {
        guard case .add(let data) = self else {
            return nil
        }
        return data
    }
}

extension DiMLSOperations {
    var basicOperation: BasicMLSOperations {
        switch self {
        case .add(let credentialedKeyPackage):
            .add(credentialedKeyPackage.keyPackage)
        }
    }
}

extension DiMLS.Dependency {
    public func encode(options: SwiftCBOR.CBOROptions) -> [UInt8] {
        toCBOR(options: options).encode()
    }

    public func toCBOR(options: SwiftCBOR.CBOROptions) -> SwiftCBOR.CBOR {
        [
            .unsignedInt(epoch),
            .byteString(.init(pskSource)),
        ]
    }

    init(cborEncoded: Data) throws {
        try self.init(
            cbor: try CBOR.decode(.init(cborEncoded)).tryUnwrap
        )

    }

    init(cbor: CBOR) throws {
        guard case .array(let array) = cbor else {
            throw CBORUsageError.incorrectDecodeType
        }
        guard array.count == 2 else {
            throw CBORUsageError.incorrectDecodeType
        }
        guard case .unsignedInt(let epoch) = array[0] else {
            throw CBORUsageError.incorrectDecodeType
        }
        guard case .byteString(let pskSource) = array[1] else {
            throw CBORUsageError.incorrectDecodeType
        }
        self.init(pskSource: .init(pskSource), epoch: epoch)
    }
}

// DiMLS.Dependency is defined in the DistributedMLS package, so conforming
// it directly to SwiftCBOR's CBOREncodable would be a retroactive
// conformance on two externally-owned types. This locally-owned box carries
// the conformance instead, only where an array of dependencies needs it.
struct DependencyCBOREncoding: CBOREncodable {
    let dependency: DiMLS.Dependency

    func encode(options: SwiftCBOR.CBOROptions) -> [UInt8] {
        toCBOR(options: options).encode()
    }

    func toCBOR(options: SwiftCBOR.CBOROptions) -> SwiftCBOR.CBOR {
        dependency.toCBOR(options: options)
    }
}
