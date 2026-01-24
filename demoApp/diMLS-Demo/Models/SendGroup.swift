//
//  SendGroup.swift
//  diMLS-Demo
//
//  Created by Mark @ Germ on 1/23/26.
//

import DistributedMLS
import Foundation
import PrototypeDiMLS
import SwiftUI

@Observable final class SendGroup {
    //var myCredential - need a data type to visually represent sequential credential
    var recipients: [Recipient]?

    init(recipients: [Recipient]?) {
        self.recipients = recipients
    }

    struct Recipient: Identifiable, Equatable {
        let referenceId: Data
        let name: String

        var id: Data { referenceId }
    }
}

extension SendGroup.Recipient: Comparable {
    static func < (lhs: SendGroup.Recipient, rhs: SendGroup.Recipient) -> Bool {
        lhs.referenceId.lexicographicallyPrecedes(rhs.referenceId)
    }
}

extension Bundle {
    func senderGroup(group: DemoClient.Group) throws -> SendGroup {
        guard let channel = try? group.lazySender.readyChannel else {
            return .init(recipients: nil)
        }

        let recipients = try channel.recipients.reduce(into: [:]) {
            result,
            recipient in
            result[recipient.referenceId] =
                SendGroup
                .Recipient(
                    referenceId: recipient.referenceId,
                    name: try name(referenceId: recipient.referenceId)
                )
        }

        return .init(recipients: .init(recipients.values).sorted())
    }
}
