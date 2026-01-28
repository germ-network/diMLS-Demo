//
//  DemoClientGroup.swift
//  diMLS-Demo
//
//  Created by Mark @ Germ on 1/23/26.
//

import DistributedMLS
import PrototypeDiMLS
import SwiftUI

typealias DemoClient = DiMLSPrototype<TieredCredential, MlsRsSendGroup>

@Observable
final class DemoClientGroup: Identifiable {
    let id: UUID
    let name: String

    let client: DemoClient
    var group: DemoGroup?

    var errorMessage: String? = nil

    private(set) var history: [HistoryEntry] = []
    var queue: [QueueEntry] = []

    init(
        id: UUID,
        name: String,
        client: DemoClient,
        group: DemoGroup?
    ) {
        self.id = id
        self.name = name
        self.client = client
        self.group = group
    }

    struct HistoryEntry: Identifiable {
        let id = UUID()
        let message: String
    }

    struct QueueEntry: Identifiable {
        let id = UUID()
        let sender: String
        let ciphertext: Data
    }

    func append(historyEntry: String) {
        history.append(.init(message: historyEntry))
    }

    func show(error: String) {
        errorMessage = error
    }

    //need bundle to look up name
    func process(message: QueueEntry, bundle: Bundle) throws {

        let plaintext: Data
        let sender: TieredCredential
        let commitResult: DiMLS.CommitResult<TieredCredential>?
        do {
            let group = try group.tryUnwrap
            let result = try group.group.received(
                ciphertext: message.ciphertext,
                senderHint: nil
            )
            sender = try TieredCredential(encoded: result.appPlaintext.sender)
            plaintext = result.appPlaintext.application
            commitResult = result.commitResult
        } catch {
            let knownDependencies = (group?.group.totalGroup.knownDependencies) ?? []

            let (_, welcomeOutput) = try client.process(
                wireWelcome: message.ciphertext,
                keyPackageId: nil,
                knownDependencies: knownDependencies
            )

            if let group {
                let result = try processHeader(
                    welcomeOutput: welcomeOutput,
                    group: group
                )
                guard let result else {
                    let senderName = try bundle.name(
                        referenceId: welcomeOutput.senderReferenceId
                    )
                    try bundle.update()
                    queue = queue.filter { $0.id != message.id }
                    history
                        .append(
                            .init(
                                message: "Received standalone welcome from \(senderName)"
                            )
                        )
                    return
                }
                (plaintext, sender) = result
                commitResult = nil
            } else {
                let result = try setupGroup(
                    welcomeOutput: welcomeOutput,
                    keyPackages: bundle.keyPackages.mapValues(\.keyPackage),
                    bundle: bundle
                )
                guard let result else {
                    try bundle.update()
                    return
                }
                (plaintext, sender) = result
                commitResult = nil
            }
        }
        let senderName = try bundle.name(referenceId: sender.referenceId)
        if let textContent = String(data: plaintext, encoding: .utf8) {
            history
                .append(
                    .init(
                        message: "Received \"\(textContent)\" from \(senderName)"
                    )
                )
        }

        if let commitResult {
            if !commitResult.added.isEmpty {
                let names = try commitResult.added.map(\.referenceId)
                    .map { try bundle.name(referenceId: $0) }

                history
                    .append(
                        .init(
                            message:
                                "Observed \(senderName) add members \(names.joined(separator: ", "))"
                        )
                    )
            }
        }
        queue = queue.filter { $0.id != message.id }

        try bundle.update()
    }

    private func setupGroup(
        welcomeOutput: DemoClient.WelcomeOutput,
        keyPackages: [DiMLS.ReferenceID: Data],
        bundle: Bundle
    ) throws -> (Data, TieredCredential)? {
        let group = try client.create(
            receivedGroup: welcomeOutput,
            keyPackages: keyPackages
        )
        self.group = .init(group: group)

        let senderName = try bundle.name(
            referenceId: welcomeOutput.senderReferenceId
        )

        history
            .append(
                .init(
                    message:
                        "Processed welcome from \(senderName) "
                )
            )

        guard let appMessage = welcomeOutput.appPrivateMessage else {
            return nil
        }

        let result = try group.received(
            privateMessage: appMessage,
            sender: welcomeOutput.senderReferenceId
        )

        return (result.application, try .init(encoded: result.sender))
    }

    private func processHeader(
        welcomeOutput: DemoClient.WelcomeOutput,
        group: DemoGroup
    ) throws -> (Data, TieredCredential)? {
        guard welcomeOutput.diWelcome.diGroupId == group.group.diGroupId else {
            throw PrototypeDiGroupError.generic("group id mismatch")
        }

        let result = try group.group.received(
            welcome: welcomeOutput,
            myCredential: client.credential
        )

        guard let result else {
            return nil
        }

        return (result.application, try .init(encoded: result.sender))
    }
}
