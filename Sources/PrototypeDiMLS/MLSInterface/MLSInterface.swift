//
//  SendGroupMLSInterface.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 12/14/25.
//

import Crypto
import DistributedMLS
import Foundation

///Define out a family of interfaces to abstract out the MLS implementation
///Only basic credentials and doesn't need to understand the higher credential system

public protocol MLSInterface {
    associatedtype Invitation: SendGroupInvitation where Invitation.ReceiveGroup == ReceiveGroup
    associatedtype SenderGroup: SenderGroupInterface
    associatedtype ReceiveGroup: ReceiveGroupInterface

    //a bit messy to deal in raw types, but much more overhead
    //to genericize the types
    static func initKeyDataFrom(keyPackage: Data) throws -> Data

    static func initEncrypt(
        plainText: Data,
        info: Data,
        keyData: Data,
        authenticating: Data
    ) throws -> CombinedHPKE

    static func initDecrypt(
        combinedHPKE: CombinedHPKE,
        privateKeyData: Data,
        context: Data,
    ) throws -> Data

    static func parse(wireFormat: Data) throws -> ReceiveGroup.MlsMessage
}

public protocol SendGroupInvitation: Archivable {
    associatedtype ReceiveGroup: ReceiveGroupInterface

    static func create(credential: Data) throws -> Archive
    var archive: Archive { get throws }

    var currentKeyPackage:
        (
            keyPackageId: DiMLS.KeyPackageId,
            keyPackageMessage: Data
        )
    { get throws }

    func initDecrypt(
        combinedHPKE: CombinedHPKE,
        context: Data,
        keyPackageId: DiMLS.KeyPackageId?,
    ) throws -> (DiMLS.KeyPackageId, Data)

    //the invitation creates a receive group (our end of a send group)
    //but the parent needs to sort out if this is a new group bundle or
    //an existing bundle
    func process(
        welcome: Data,
        keyPackageId: DiMLS.KeyPackageId?,
        diGroupContext: Data,
        keyedDependency: DiMLS.KeyedDependency?
    ) throws -> (
        DiMLS.KeyPackageId,
        ReceiveGroup.Archive,
        DiMLS.EpochID,
        dependencyKey: Data,
        headerKey: Data
    )
}

//Simplified set of operations
public protocol SenderGroupInterface {
    associatedtype Archive: Sendable, Codable
    init(archive: Archive) throws
    var archive: Archive { get throws }

    //returns welcome message if adding is nonempty
    static func create(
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
    )

    // application messages only
    func encrypt(
        plaintext: Data,
        authenticating: Data
    ) throws -> Data

    func commit(
        input: BasicMLSCommitInput,
        authenticating: Data
    ) throws -> (
        commitMessage: Data,
        coveringProposals: [Data],
        welcome: Data?
    )

    //state
    var myCredential: Data { get throws }
    func currentEpoch() -> UInt64
    func recipients() throws -> [Data]

    func headerKey(diGroupId: Data) throws -> SymmetricKey
    func exportDependencyKey(diGroupContext: Data) throws -> Data
}

public protocol ReceiveGroupInterface {
    associatedtype Archive: ReceiveGroupArchive
    associatedtype MlsMessage: MlsMessageInterface
    init(archive: Archive) throws
    var archive: Archive { get throws }

    static func createBundleFrom(receivedGroup: Archive) throws -> (
        myCredential: Data,
        sender: Data,
        recipients: Set<Data>  //encoded credential
    )

    var groupId: Data { get }

    func apply(commit: MlsMessage, covering: [MlsMessage]) throws -> ([Data])
    func decrypt(appMessage: MlsMessage) throws -> DiMLS.AppPlaintext

    func exportDependencyKey(diGroupContext: Data) throws -> Data

    var epoch: DiMLS.EpochID { get }
}

public protocol ReceiveGroupArchive: Sendable, Codable {
    var recipients: Set<Data> { get }
    var sender: Data { get throws }
}

struct MLSCommitEffect {
    let added: [Data]
}
