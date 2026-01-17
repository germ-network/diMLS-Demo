//
//  TieredCredential.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 12/1/25.
//

import Crypto
import DistributedMLS
import Foundation

//2-part credential, with a fixed reference id and a mutable id
//AS needs to validate the binding between reference id and mutable id

public struct TieredCredential: DiMLSCredential {
    public let referenceId: Data
    let mutableId: Data

    public var encoded: Data {
        UInt32(referenceId.count).wireFormat + referenceId + mutableId
    }

    public init(encoded: Data) throws {
        let (referencelength, consumed) = try UInt32.parse(encoded)
        guard encoded.count > UInt32(consumed) + referencelength else {
            throw TieredCredentialError.incorrectDataLength
        }

        self.referenceId = encoded[consumed..<consumed + Int(referencelength)]
        self.mutableId = encoded[(consumed + Int(referencelength))...]
    }

    public init(referenceId: Data, mutableId: Data) {
        self.referenceId = referenceId
        self.mutableId = mutableId
    }
}

///Compactly represent as a UInt8 if possible, overflowing at Uint8.max to 4 + 1 bytes
extension UInt32 {
    public static func parse(_ input: Data) throws -> (UInt32, Int) {
        guard let prefix = input.first else {
            throw TieredCredentialError.incorrectDataLength
        }
        if prefix < UInt8.max {
            return (.init(prefix), 1)
        } else {
            // the UInt32 initializer will check width and make a copy
            let result = try UInt32(
                dataRepresentation:
                    input
                    .suffix(from: input.startIndex + 1)
                    .prefix(MemoryLayout<UInt32>.size)
            )

            return (result, 1 + MemoryLayout<UInt32>.size)
        }
    }

    public var wireFormat: Data {
        if self < UInt8.max {
            .init([UInt8(self)])
        } else {
            [UInt8.max] + dataRepresentation
        }
    }

}

extension UInt32 {
    var dataRepresentation: Data {
        var endian = bigEndian
        return Data(bytes: &endian, count: MemoryLayout<UInt32>.size)
    }

    init(dataRepresentation: Data) throws {
        let copy = Data(dataRepresentation)  //in case a slice is passed in
        guard copy.count == MemoryLayout<UInt32>.size else {
            throw TieredCredentialError.incorrectDataLength
        }

        let bigEndian = copy.withUnsafeBytes { rawBuffer in
            rawBuffer.load(as: UInt32.self)
        }

        self = .init(bigEndian: bigEndian)
    }
}

extension UInt64 {
    var dataRepresentation: Data {
        var endian = bigEndian
        return Data(bytes: &endian, count: MemoryLayout<UInt64>.size)
    }

    init(dataRepresentation: Data) throws {
        let copy = Data(dataRepresentation)  //in case a slice is passed in
        guard copy.count == MemoryLayout<UInt64>.size else {
            throw TieredCredentialError.incorrectDataLength
        }

        let bigEndian = copy.withUnsafeBytes { rawBuffer in
            rawBuffer.load(as: UInt64.self)
        }

        self = .init(bigEndian: bigEndian)
    }
}

enum TieredCredentialError: Error {
    case incorrectDataLength
}
