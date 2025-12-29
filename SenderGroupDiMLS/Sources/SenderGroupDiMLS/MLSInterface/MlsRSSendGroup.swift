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
    public static func createBundleFrom(
        receivedGroup: Archive,
        diMlsWelcome: DiMLS.Welcome
    ) throws -> (
        myCredential: Data,
        sender: Data,
        recipients: Set<Data>  //credential
    ) {
        return (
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
