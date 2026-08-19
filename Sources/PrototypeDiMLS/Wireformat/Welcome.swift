//
//  Welcome.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 1/2/26.
//

import DistributedMLS
import Foundation
import SwiftCBOR

public struct DiPrototypeWelcome: Sendable {
    public let wireFormat: WireFormat
    //not transmitted
    public let recipientInitKeyData: Data
    public let recipientInfo: Data  //for HPKE info field
    public let epoch: UInt64  //which epoch this starts

    public struct WireFormat: Sendable, Codable {
        public let diGroupId: Data
        //welcome has a set of credentials. obligated to use the credential
        //only for members who have already joined
        //what epoch of their send group corresponds to the Credential
        public let joinedMembers: [DiMLS.ReferenceID: UInt64]
        public let mlsWelcome: Data
        public let dependency: DiMLS.Dependency?
        //with a deterministic encoding, we can sign over the previous with
        //the MLS signing key
        public let signature: Data

    }

    private init(
        wireFormat: WireFormat,
        recipientInitKeyData: Data,
        recipientInfo: Data,
        epoch: UInt64
    ) {
        self.wireFormat = wireFormat
        self.recipientInitKeyData = recipientInitKeyData
        self.recipientInfo = recipientInfo
        self.epoch = epoch
    }

    init(
        diGroupId: Data,
        joinedMembers: [DiMLS.ReferenceID: UInt64],
        mlsWelcome: Data,
        dependency: DiMLS.Dependency?,
        recipientInitKeyData: Data,
        recipientInfo: Data,
        epoch: UInt64
    ) {
        self.init(
            wireFormat: .init(
                diGroupId: diGroupId,
                joinedMembers: joinedMembers,
                mlsWelcome: mlsWelcome,
                dependency: dependency,
                //todo: fill in this signature
                signature: .init()
            ),
            recipientInitKeyData: recipientInitKeyData,
            recipientInfo: recipientInfo,
            epoch: epoch
        )
    }

    func headerEncrypt<M: MLSInterface>(
        privateMessage: Data,
        interface: M.Type
    ) throws -> Data {
        .init(
            try M.initEncrypt(
                plainText: privateMessage,
                info: recipientInfo,
                keyData: recipientInitKeyData,
                authenticating: .init()
            ).encode(options: .init()))
    }
}

//extension DiPrototypeWelcome: DiWelcome {}

extension DiPrototypeWelcome: Archivable {
    public struct Archive: Codable, Sendable {
        public let wireFormat: WireFormat
        //not transmitted
        public let recipientInitKeyData: Data
        let recipientInfo: Data
        public let epoch: UInt64
    }

    public init(archive: Archive) throws {
        self.init(
            wireFormat: archive.wireFormat,
            recipientInitKeyData: archive.recipientInitKeyData,
            recipientInfo: archive.recipientInfo,
            epoch: archive.epoch
        )
    }

    public var archive: Archive {
        .init(
            wireFormat: wireFormat,
            recipientInitKeyData: recipientInitKeyData,
            recipientInfo: recipientInfo,
            epoch: epoch
        )
    }
}

extension DiPrototypeWelcome.WireFormat: CBOREncodable {
    public func encode(options: SwiftCBOR.CBOROptions) -> [UInt8] {
        toCBOR(options: options).encode()
    }

    public func toCBOR(options: SwiftCBOR.CBOROptions) -> SwiftCBOR.CBOR {
        [
            .byteString(.init(diGroupId)),
            joinedMembers.toCBOR(),
            .byteString(.init(mlsWelcome)),
            .byteString(.init(signature)),
            [dependency].compactMap(\.self).map(DependencyCBOREncoding.init(dependency:)).toCBOR(),
        ]
    }

    init(intermediateCbor: [CBOR]) throws {
        guard intermediateCbor.count == 5 else {
            throw CBORUsageError.incorrectDecodeType
        }
        guard case .byteString(let diGroupIdCBOR) = intermediateCbor[0] else {
            throw CBORUsageError.incorrectDecodeType
        }
        guard case .map(let innerMap) = intermediateCbor[1] else {
            throw CBORUsageError.incorrectDecodeType
        }
        guard case .byteString(let mlsWelcome) = intermediateCbor[2] else {
            throw CBORUsageError.incorrectDecodeType
        }
        guard case .byteString(let signature) = intermediateCbor[3] else {
            throw CBORUsageError.incorrectDecodeType
        }
        guard case .array(let array) = intermediateCbor[4] else {
            throw CBORUsageError.incorrectDecodeType
        }

        let dependency: DiMLS.Dependency?
        if array.isEmpty {
            dependency = nil
        } else {
            let dependencyEncoded = try array.expectOne
            dependency = try .init(cbor: dependencyEncoded)
        }

        self.init(
            diGroupId: .init(diGroupIdCBOR),
            joinedMembers: try .init(cborMap: innerMap),
            mlsWelcome: .init(mlsWelcome),
            dependency: dependency,
            signature: .init(signature)
        )
    }
}

//extension DiMLS.Dep: @retroactive CBOREncodable {
//    public func encode(options: SwiftCBOR.CBOROptions) -> [UInt8] {
//        toCBOR(options: .init()).encode()
//    }
//
//    public func toCBOR(options: SwiftCBOR.CBOROptions) -> SwiftCBOR.CBOR {
//        [
//            .byteString(.init(dependency.pskSource)),
//            .unsignedInt(dependency.epoch),
//        ]
//    }
//
//    init(intermediateCbor: CBOR) throws {
//        guard case .array(let array) = intermediateCbor else {
//            throw CBORUsageError.incorrectDecodeType
//        }
//
//        guard case .byteString(let dependentId) = intermediateCbor[4] else {
//            throw CBORUsageError.incorrectDecodeType
//        }
//        guard case .unsignedInt(let epoch) = intermediateCbor[5] else {
//            throw CBORUsageError.incorrectDecodeType
//        }
//
//        self.init(
//            dependency: .ini,
//            keyData: <#T##Data#>
//        )
//    }
//}

// No CBOREncodable conformance needed here: SwiftCBOR's own
// `Dictionary where Key/Value: CBOREncodable` extension already supplies
// `toCBOR`/`encode` for this type, so declaring one would only add an
// unnecessary retroactive conformance on two externally-owned types.
extension [DiMLS.ReferenceID: UInt64] {
    init(cborMap: [CBOR: CBOR]) throws {
        //a bit gross as we have to unpack types on each value

        let transformed: [(Data, UInt64)] =
            try cborMap
            .map { key, value in
                guard case .byteString(let data) = key else {
                    throw CBORUsageError.incorrectDecodeType
                }
                guard case .unsignedInt(let uInt) = value else {
                    throw CBORUsageError.incorrectDecodeType
                }
                return (Data(data), uInt)
            }

        self = try .init(
            transformed,
            uniquingKeysWith: { _, _ in
                throw CBORUsageError.duplicateKey
            })
    }
}
//
//extension UInt64?: @retroactive CBOREncodable {
//
//}
