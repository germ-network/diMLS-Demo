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
    public let diGroupId: Data
    //DiGroupContext, except for the member set, which is already part o
    //the welcome
    public let removed: [DiGroupContext.Removed]

    public let mlsWelcome: Data
    //with a deterministic encoding, we can sign over the previous with
    //the MLS signing key
    public let signature: Data

    private init(
        diGroupId: Data,
        removed: [DiGroupContext.Removed],
        mlsWelcome: Data,
        signature: Data
    ) {
        self.diGroupId = diGroupId
        self.removed = removed
        self.mlsWelcome = mlsWelcome
        self.signature = signature
    }

    init(diGroupContext: DiGroupContext.Archive, mlsWelcome: Data) {
        self.init(
            diGroupId: diGroupContext.diGroupId,
            removed: diGroupContext.removed,
            mlsWelcome: mlsWelcome,
            //todo: fill in this signature
            signature: .init()
        )
    }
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

extension DiGroupContext {
    convenience init(
        prototypeWelcome: DiPrototypeWelcome,
        members: Set<DiMLS.ReferenceID>
    ) {
        self.init(
            archive: .init(  //use archive format
                diGroupId: prototypeWelcome.diGroupId,
                members: members,
                removed: prototypeWelcome.removed
            )
        )
    }
}
