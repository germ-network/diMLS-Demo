//
//  Commit.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 1/2/26.
//

import DiMLS
import Foundation

public struct DiPrototypeCommit: Sendable, Codable {
    let mlsCommit: Data
    public let epoch: UInt64
}

extension DiPrototypeCommit: DiCommit {}

extension DiPrototypeCommit: Archivable {
    public init(archive: DiPrototypeCommit) throws {
        self = archive
    }

    public typealias Archive = Self
}

extension [DiGroupContext.Removed] {
    var formatForSigning: Data {
        UInt32(count).wireFormat + map(\.formatForSigning).joined()
    }
}
