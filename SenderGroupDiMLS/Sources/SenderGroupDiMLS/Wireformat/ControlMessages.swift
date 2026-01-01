//
//  ControlMessages.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 12/30/25.
//

import DiMLS
import Foundation

///State mutations requried to process a subsequent applicaton message.

public enum ControlMessages: Sendable, Codable {
    case welcome(DiPrototypeWelcome)
    case commit(DiPrototypeCommit)

    public var asWelcome: DiPrototypeWelcome? {
        guard case .welcome(let diPrototypeWelcome) = self else {
            return nil
        }
        return diPrototypeWelcome
    }

    public var asCommit: DiPrototypeCommit? {
        guard case .commit(let diPrototypeCommit) = self else {
            return nil
        }
        return diPrototypeCommit
    }
}

extension ControlMessages: DiControlMessage {

}

public struct DiPrototypeWelcome: Sendable, Codable {
    public let context: DiGroupContext.Snapshot
    public let mlsWelcome: Data
    //with a deterministic encoding, we can sign over the previous with
    //the MLS signing key
    public let signature: Data
}

extension DiGroupContext.Snapshot {
    func formatForSigning(mlsWelcome: Data) -> Data {
        UInt32(diGroupId.count).wireFormat + diGroupId
            + removed.formatForSigning
            + UInt32(mlsWelcome.count).wireFormat + mlsWelcome
    }
}

extension DiPrototypeWelcome: DiWelcome {

}

extension DiGroupContext.Removed {
    var formatForSigning: Data {
        UInt32(
            referenceId.count
        ).wireFormat + referenceId + epoch.dataRepresentation
    }
}

public struct DiPrototypeCommit: Sendable, Codable {
    let mlsCommit: Data
}

extension DiPrototypeCommit: DiCommit {}

extension [DiGroupContext.Removed] {
    var formatForSigning: Data {
        UInt32(count).wireFormat + map(\.formatForSigning).joined()
    }
}
