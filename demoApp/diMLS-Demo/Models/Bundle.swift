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

    var clients = [DemoClientGroup]()
    var errorMessage: String? = nil

    init() {
        reset()
    }
    
    func reset() {
        errorMessage = nil
        do {
            let client = try DemoClient.create(credential: .mock())
            let name = Self.names[0]

            let member = DemoClientGroup(
                id: .init(),
                name: name,
                client: client,
                group: nil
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

    func initDiGroup() throws {
        let client = try clients.expectOne
        assert(client.group == nil)
        let group = try client.client.createGroup()
        client.group = .init(group: group)
        try update()
    }

    func inviteNew(from sender: DemoClientGroup, group: DemoGroup) throws {
        let newClient = try DemoClient.create(credential: .mock())
        let (_, newKeyPackage) = try newClient.currentKeyPackage

        try group.group.stageAdd(member: newKeyPackage)

        //        if sender.group.needsSendChannelSetup {
        //            try createSendChannel(client: sender)
        //        }
        //
        //        let welcomeAppmessage = "introducing \(nextName())".utf8Data
        //        let encryptOutputs = try sender.group.encryptWithCommits(
        //            plaintext: welcomeAppmessage,
        //            authenticating: .init(),
        //            staplingCommit: true
        //        )
        //
        //        let newMemberChannel = try encryptOutputs[newClient.credential].tryUnwrap
        //
        //        //load the other commits or welcomes
        //        for (key, channel) in encryptOutputs {
        //            guard key != newClient.credential else {
        //                continue
        //            }
        //            let recipient = clients.filter { $0.client.credential == key }
        //                .expectOne
        //            recipient.queue.append(
        //                .init(
        //                    sender: sender.name,
        //                    ciphertext: channel.privateMessage
        //                )
        //            )
        //        }
        //
        //        //new member starts receiving
        //        let (_, welcomeOutput) = try newClient.process(
        //            wireWelcome: newMemberChannel.privateMessage,
        //            keyPackageId: newKpkgId,
        //            knownDependencies: []  //new member has no dependency before being added
        //        )
        //
        //        let dependency = try welcomeOutput.keyedDependency.tryUnwrap
        //
        //        let newDiGroup = try newClient.create(
        //            receivedGroup: welcomeOutput,
        //            keyPackages: keyPackages.mapValues(\.keyPackage),
        //        )
        //
        //        let appCiphertext = try welcomeOutput.appPrivateMessage.tryUnwrap
        //        let result = try newDiGroup.received(privateMessage: appCiphertext)
        //
        //        //decoupled send group creation from encryption path
        //        assert(newDiGroup.needsSendChannelSetup)

        let newMember = DemoClientGroup(
            id: .init(),
            name: nextName(),
            client: newClient,
            group: nil
        )
        clients.append(newMember)
        try update()

        sender.append(historyEntry: "prepared to invite \(newMember.name)")
        newMember.append(historyEntry: "invited by \(sender.name)")
    }

    private func createSendChannel(
        client: DemoClient,
        group: DemoGroup
    ) throws {
        let snapshot = try group.group.prepareSendChannelSetup()

        try group.group.setupChannel(
            input: .init(
                snapshotId: snapshot.id,
                diGroupID: snapshot.diGroupID,
                myCredential: client.credential,
                remotes: snapshot.remotes.reduce(into: [:]) {
                    result,
                    remote in
                    let keyPackage =
                        try clients
                        .filter {
                            $0.client.credential.referenceId == remote.key
                        }
                        .expectOne
                        .client
                        .currentKeyPackage.keyPackage

                    result[remote.key] = .init(
                        keyPackage: keyPackage,
                        theirEpoch: remote.value.epoch
                    )
                },
                dependency: snapshot.dependency
            )
        )
    }

    private func nextName() -> String {
        let index = clients.count % Self.names.count
        return Self.names[index]
    }

    func encryptAndSend(message: String, sender: DemoClientGroup, group: DemoGroup) throws {
        //shim for demo
        let didSetupChannel = group.group.needsSendChannelSetup

        if group.group.needsSendChannelSetup {
            try createSendChannel(client: sender.client, group: group)
        }

        let encryptOutputs = try group.group.encryptWithCommits(
            plaintext: message.utf8Data,
            authenticating: .init(),
            staplingCommit: true
        )

        guard !encryptOutputs.isEmpty else {
            sender.show(error: "no recipients in the send group")
            return
        }

        var recipients = [String]()
        for (credential, output) in encryptOutputs {
            let recipient = try client(referenceId: credential.referenceId)

            if didSetupChannel {
                if let previous = output.additionalCommits.last {
                    recipient.queue.append(
                        .init(
                            sender: sender.name,
                            ciphertext: previous.commit
                        )
                    )
                }
            }

            recipient.queue.append(
                .init(
                    sender: sender.name,
                    ciphertext: output.privateMessage
                )
            )
            recipient
                .append(historyEntry: "received ciphertext from \(sender.name)")
            recipients.append(recipient.name)
        }
        sender
            .append(
                historyEntry: "Encrypted \"\(message)\" to \(recipients.joined(separator: ", "))"
            )
        try update()
    }

    func name(referenceId: DiMLS.ReferenceID) throws -> String {
        try clients
            .filter { $0.client.credential.referenceId == referenceId }
            .expectOne
            .name
    }

    func update() throws {
        for client in clients {
            if let group = client.group {
                group.observedGroup = try observedGroup(group: group.group)
                group.sendGroup = try senderGroup(group: group.group)
            }
            client.errorMessage = nil
        }
    }

    private func client(referenceId: DiMLS.ReferenceID) throws -> DemoClientGroup {
        try clients
            .filter { $0.client.credential.referenceId == referenceId }
            .expectOne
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
