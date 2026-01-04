//
//  Commit.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 1/2/26.
//

import DiMLS
import Foundation
import SwiftCBOR

public struct DiPrototypeCommit: Sendable, Codable {
    let wireFormat: WireFormat
    let headerKeyData: Data
    public let epoch: UInt64

    func headerEncrypt(privateMessage: Data) throws -> Data {
        throw SenderGroupError.notImplemented
    }
}

extension DiPrototypeCommit {
    struct WireFormat: CBOREncodable, Sendable, Codable {
        let mlsCommit: Data
        let proposal: Data

        init(mlsCommit: Data, proposal: Data) {
            self.mlsCommit = mlsCommit
            self.proposal = proposal
        }

        func encode(options: SwiftCBOR.CBOROptions) -> [UInt8] {
            toCBOR(options: options).encode()
        }

        func toCBOR(options: SwiftCBOR.CBOROptions) -> SwiftCBOR.CBOR {
            [
                .byteString(.init(mlsCommit)),
                .byteString(.init(proposal)),
            ]
        }

        init(intermediateCbor: [CBOR]) throws {
            guard intermediateCbor.count == 2 else {
                throw CBORUsageError.incorrectDecodeType
            }
            guard case .byteString(let mlsCommit) = intermediateCbor[0] else {
                throw CBORUsageError.incorrectDecodeType
            }
            guard case .byteString(let proposal) = intermediateCbor[1] else {
                throw CBORUsageError.incorrectDecodeType
            }
            self.init(
                mlsCommit: .init(mlsCommit),
                proposal: .init(proposal)
            )
        }
    }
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
