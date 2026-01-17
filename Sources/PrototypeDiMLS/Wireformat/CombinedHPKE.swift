//
//  CombinedHPKE.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 1/3/26.
//

import Foundation
import SwiftCBOR

public struct CombinedHPKE {
    let cipherText: Data
    let encapsulatedKey: Data
}

extension CombinedHPKE: CBOREncodable {
    public func encode(options: SwiftCBOR.CBOROptions) -> [UInt8] {
        toCBOR(options: options).encode()
    }

    public func toCBOR(options: SwiftCBOR.CBOROptions) -> SwiftCBOR.CBOR {
        [
            .byteString(.init(cipherText)),
            .byteString(.init(encapsulatedKey)),
        ]
    }

    init(cbor: Data) throws {
        let decoded = try CBOR.decode(.init(cbor))
        guard case .array(let array) = decoded, array.count == 2 else {
            throw CBORUsageError.incorrectDecodeType
        }
        guard case .byteString(let cipherText) = array[0] else {
            throw CBORUsageError.incorrectDecodeType
        }
        guard case .byteString(let encapsulatedKey) = array[1] else {
            throw CBORUsageError.incorrectDecodeType
        }

        self.init(
            cipherText: .init(cipherText),
            encapsulatedKey: .init(encapsulatedKey)
        )
    }
}
