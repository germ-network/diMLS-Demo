//
//  Commit.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 1/2/26.
//

import Crypto
import DistributedMLS
import Foundation
import SwiftCBOR

public struct DiPrototypeCommit: Sendable, Codable {
    let wireFormat: WireFormat
    let headerKeyData: Data
    public let epoch: UInt64

    func headerEncrypt(privateMessage: Data) throws -> Data {
        let symmetricKey = SymmetricKey(data: headerKeyData)
        return try ChaChaPoly.seal(privateMessage, using: symmetricKey).combined
    }
}

extension DiPrototypeCommit {
    struct WireFormat: CBOREncodable, Sendable, Codable {
        let mlsCommit: Data
        let coveredProposals: [Data]
        //for their send group
        let remoteProposal: Data

        init(mlsCommit: Data, coveredProposals: [Data], remoteProposal: Data) {
            self.mlsCommit = mlsCommit
            self.coveredProposals = coveredProposals
            self.remoteProposal = remoteProposal
        }

        func encode(options: SwiftCBOR.CBOROptions) -> [UInt8] {
            toCBOR(options: options).encode()
        }

        func toCBOR(options: SwiftCBOR.CBOROptions) -> SwiftCBOR.CBOR {
            [
                .byteString(.init(mlsCommit)),
                .array(
                    coveredProposals.map {
                        .byteString($0.encode())
                    }),
                .byteString(.init(remoteProposal)),
            ]
        }

        init(intermediateCbor: [CBOR]) throws {
            guard intermediateCbor.count == 3 else {
                throw CBORUsageError.incorrectDecodeType
            }
            guard case .byteString(let mlsCommit) = intermediateCbor[0] else {
                throw CBORUsageError.incorrectDecodeType
            }
            guard case .array(let array) = intermediateCbor[1] else {
                throw CBORUsageError.incorrectDecodeType
            }
            guard case .byteString(let remoteProposal) = intermediateCbor[2] else {
                throw CBORUsageError.incorrectDecodeType
            }
            let myProposals = try array.map {
                guard case .byteString(let bytes) = $0 else {
                    throw CBORUsageError.incorrectDecodeType
                }
                guard case .byteString(let innerBytes) = try CBOR.decode(bytes) else {
                    throw CBORUsageError.incorrectDecodeType
                }
                return Data(innerBytes)
            }
            self.init(
                mlsCommit: .init(mlsCommit),
                coveredProposals: myProposals,
                remoteProposal: .init(remoteProposal)
            )
        }
    }
}

//extension DiPrototypeCommit: DiCommit {}

extension DiPrototypeCommit: Archivable {
    public init(archive: DiPrototypeCommit) throws {
        self = archive
    }

    public typealias Archive = Self
}
