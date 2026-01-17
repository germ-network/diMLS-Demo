//
//  StapledMessage.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 12/29/25.
//

import Foundation
import SwiftCBOR

//welcome attaches a keyPackage for the corresponding sender leafNode
struct StapledMessage: CBOREncodable {
    let appMessage: Data
    let control: ControlMessageState.WireFormat

    init(appMessage: Data, control: ControlMessageState.WireFormat) {
        self.appMessage = appMessage
        self.control = control
    }

    func toCBOR(options: SwiftCBOR.CBOROptions) -> SwiftCBOR.CBOR {
        [.byteString(.init(appMessage)), control.toCBOR(options: options)]
    }

    func encode(options: SwiftCBOR.CBOROptions) -> [UInt8] {
        toCBOR(options: options).encode()
    }

    init(cbor: Data) throws {
        let decoded = try CBOR.decode(.init(cbor))
        guard case .array(let array) = decoded, array.count == 2 else {
            throw CBORUsageError.incorrectDecodeType
        }
        guard case .byteString(let appMessage) = array[0] else {
            throw CBORUsageError.incorrectDecodeType
        }
        guard case .array(let welcomeArray) = array[1] else {
            throw CBORUsageError.incorrectDecodeType
        }
        self.init(
            appMessage: .init(appMessage),
            control: try .init(array: welcomeArray)
        )
    }

    static func process(headerDecrypted: Data) throws -> (
        ControlMessageState.WireFormat,
        Data?
    ) {
        let decoded = try CBOR.decode(.init(headerDecrypted))

        guard case .array(let array) = decoded else {
            throw CBORUsageError.incorrectDecodeType
        }

        guard array.count == 2 else {
            throw CBORUsageError.incorrectDecodeType
        }

        switch array[0] {
        case .byteString(let appMessage):
            guard case .array(let welcome) = array[1] else {
                throw CBORUsageError.incorrectDecodeType
            }

            return (
                try .init(array: welcome),
                .init(appMessage)
            )
        case .simple:
            return (try .init(array: array), nil)

        default:
            throw CBORUsageError.incorrectDecodeType
        }
    }
}
