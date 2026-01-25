//
//  DemoClientGroup.swift
//  diMLS-Demo
//
//  Created by Mark @ Germ on 1/23/26.
//

import PrototypeDiMLS
import SwiftUI

typealias DemoClient = DiMLSPrototype<TieredCredential, MlsRsSendGroup>

@Observable
final class DemoClientGroup: Identifiable {
    let id: UUID
    let name: String

    let client: DemoClient
    let group: DemoClient.Group

    //transparency about internal state
    //can't make the external objects @Observable, so we copy the values out
    var observedGroup: ObservedGroup
    var sendGroup: SendGroup

    var errorMessage: String? = nil

    private(set) var history: [HistoryEntry] = []
    var queue: [QueueEntry] = []

    init(
        id: UUID,
        name: String,
        client: DemoClient,
        group: DemoClient.Group,
        observedGroup: ObservedGroup,
        sendGroup: SendGroup
    ) {
        self.id = id
        self.name = name
        self.client = client
        self.group = group
        self.observedGroup = observedGroup
        self.sendGroup = sendGroup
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
    
    func process(message: QueueEntry) throws {
        
    }
}
