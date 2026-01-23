//
//  Bundle.swift
//  diMLS-Demo
//
//  Created by Mark @ Germ on 12/14/25.
//

import CryptoKit
import DistributedMLS
import Foundation
import PrototypeDiMLS
import SwiftUI

@Observable
final class Bundle {
    static let names = ["Alex", "Blair", "Charlie", "Dawn", "Eve", "Francis", "Gary"]

    var clients: [DemoClientGroup]
    var errorMessage: String? = nil

    init() {
        do {
            let client = try DemoClient.create(credential: .mock())
            let group = try client.createGroup()

            let member = DemoClientGroup(
                id: .init(),
                name: Self.names[0],
                client: client,
                group: group
            )
            clients = [member]
        } catch {
            print("Initializing Bundle: \(error)")
            clients = []
        }
    }

    var keyPackages: [DiMLS.ReferenceID: DiMLS.CredentialedKeyPackage<TieredCredential>] {
        clients.reduce(into: [:]) { accumulator, item in
            do {
                accumulator[item.client.credential.referenceId] =
                    try item
                    .client.currentKeyPackage.keyPackage
            } catch {
                print("Error getting current keyPackage: \(error)")
            }
        }
    }

    func inviteNew(from client: DemoClientGroup) throws {
        if client.group.needsSendChannelSetup {
            try createSendChannel(client: client)
        }

        let newClient = try DemoClient.create(credential: .mock())
        let (newKpkgId, newKeyPackage) = try newClient.currentKeyPackage

        try client.group.stageAdd(member: newKeyPackage)

        let welcomeAppmessage = "introducing \(nextName)".utf8Data
        let encryptOutputs = try client.group.encryptWithCommits(
            plaintext: welcomeAppmessage,
            authenticating: .init(),
            staplingCommit: true
        )

        let newMemberChannel = try encryptOutputs[newClient.credential].tryUnwrap

        //new member starts receiving
        let (_, welcomeOutput) = try newClient.process(
            wireWelcome: newMemberChannel.privateMessage,
            keyPackageId: newKpkgId,
            knownDependencies: []
        )

        let dependency = try welcomeOutput.keyedDependency.tryUnwrap

        let newDiGroup = try newClient.create(
            receivedGroup: welcomeOutput,
            keyPackages: keyPackages.mapValues(\.keyPackage),
        )

        let appCiphertext = try welcomeOutput.appPrivateMessage.tryUnwrap
        let result = try newDiGroup.received(privateMessage: appCiphertext)

        //decoupled send group creation from encryption path
        assert(newDiGroup.needsSendChannelSetup)

        let newMember = DemoClientGroup(
            id: .init(),
            name: nextName(),
            client: newClient,
            group: newDiGroup
        )
        clients.append(newMember)
    }

    private func createSendChannel(client: DemoClientGroup) throws {
        let members = try client.group.prepareSendChannelSetup()

        let keys = try members.mapValues { participant in
            try clients
                .filter {
                    $0.client.credential.referenceId == participant.referenceId
                }
                .expectOne
                .client
                .currentKeyPackage
        }

        try client.group.setupChannel(
            myCredential: client.client.credential,
            members: members,
            keys: keyPackages
        )
    }

    private func client(referenceId: DiMLS) throws {

    }

    private func nextName() -> String {
        let index = clients.count % Self.names.count
        return Self.names[index]
    }
}

typealias DemoClient = DiMLSPrototype<TieredCredential, MlsRsSendGroup>

@Observable
final class DemoClientGroup: Identifiable {
    let id: UUID
    let name: String

    let client: DemoClient
    let group: DemoClient.Group

    init(id: UUID, name: String, client: DemoClient, group: DemoClient.Group) {
        self.id = id
        self.name = name
        self.client = client
        self.group = group
    }
}

extension TieredCredential {
    static func mock() -> Self {
        .init(
            referenceId: SymmetricKey(size: .bits128).dataRepresentation,
            mutableId: SymmetricKey(size: .bits128).dataRepresentation
        )
    }
}

extension ContiguousBytes {
    var dataRepresentation: Data {
        withUnsafeBytes {
            Data(Array($0))
        }
    }
}
