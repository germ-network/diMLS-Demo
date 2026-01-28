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
            let (_, result) = try client.process(
                wireWelcome: message.ciphertext,
                keyPackageId: nil,
                knownDependencies: []
            )

            if let group {
                guard result.diWelcome.diGroupId == group.group.diGroupId else {
                    throw PrototypeDiGroupError.generic("group id mismatch")
                }
                guard let privateMessage = result.appPrivateMessage else {
                    return
                }
                plaintext = try group.group
                    .received(privateMessage: privateMessage).application

                sender = result.sender
                commitResult = nil
            } else {

                let group = try client.create(
                    receivedGroup: result,
                    keyPackages: bundle.keyPackages.mapValues(\.keyPackage)
                )

                self.group = .init(group: group)
                try bundle.update()
                return
            }
        }
        let senderName = try bundle.name(referenceId: sender.referenceId)
        if let textContent = String(data: plaintext, encoding: .utf8) {
            history
                .append(
                    .init(
                        message: "Received \(textContent) from \(senderName)"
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
    }
}
