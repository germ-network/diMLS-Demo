//
//  Welcome.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 1/2/26.
//

import DiMLS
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
        public let joinedMembers: [DiMLS.ReferenceID: Bool]
        public let removed: [DiGroupContext.Removed]
        public let mlsWelcome: Data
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
        diGroupContext: DiGroupContext.Archive,
        joinedMembers: [DiMLS.ReferenceID: Bool],
        mlsWelcome: Data,
        recipientInitKeyData: Data,
        recipientInfo: Data,
        epoch: UInt64
    ) {
        self.init(
            wireFormat: .init(
                diGroupId: diGroupContext.diGroupId,
                joinedMembers: joinedMembers,
                removed: diGroupContext.removed,
                mlsWelcome: mlsWelcome,
                //todo: fill in this signature
                signature: .init()
            ),
            recipientInitKeyData: recipientInitKeyData,
            recipientInfo: recipientInfo,
            epoch: epoch
        )
    }

    func headerEncrypt<M: SendGroupMLSInterface>(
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

extension DiGroupContext.Snapshot {
    func formatForSigning(mlsWelcome: Data) -> Data {
        UInt32(diGroupId.count).wireFormat + diGroupId
            + removed.formatForSigning
            + UInt32(mlsWelcome.count).wireFormat + mlsWelcome
    }
}

extension DiPrototypeWelcome: DiWelcome {}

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
            .array(removed.map { $0.toCBOR(options: options) }),
            .byteString(.init(mlsWelcome)),
            .byteString(.init(signature)),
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
        guard case .array(let innerArray) = intermediateCbor[2] else {
            throw CBORUsageError.incorrectDecodeType
        }
        guard case .byteString(let mlsWelcome) = intermediateCbor[3] else {
            throw CBORUsageError.incorrectDecodeType
        }
        guard case .byteString(let signature) = intermediateCbor[4] else {
            throw CBORUsageError.incorrectDecodeType
        }

        let removed: [DiGroupContext.Removed] =
            try innerArray
            .map {
                guard case .array(let removedCbor) = $0 else {
                    throw CBORUsageError.incorrectDecodeType
                }
                return try .init(intermediateCbor: removedCbor)
            }

        self.init(
            diGroupId: .init(diGroupIdCBOR),
            joinedMembers: try .init(cborMap: innerMap),
            removed: removed,
            mlsWelcome: .init(mlsWelcome),
            signature: .init(signature)
        )
    }
}

//properties were:
//  public let referenceId: Data
//  public let epoch: UInt64
extension DiGroupContext.Removed: @retroactive CBOREncodable {
    public func encode(options: SwiftCBOR.CBOROptions) -> [UInt8] {
        toCBOR(options: options).encode()
    }

    public func toCBOR(options: CBOROptions) -> CBOR {
        [.byteString(.init(referenceId)), .unsignedInt(epoch)]
    }

    init(intermediateCbor: [CBOR]) throws {
        guard intermediateCbor.count == 2 else {
            throw CBORUsageError.incorrectDecodeType
        }
        guard case .byteString(let referenceId) = intermediateCbor[0] else {
            throw CBORUsageError.incorrectDecodeType
        }
        guard case .unsignedInt(let epoch) = intermediateCbor[1] else {
            throw CBORUsageError.incorrectDecodeType
        }
        self.init(referenceId: .init(referenceId), epoch: epoch)
    }

    var formatForSigning: Data {
        UInt32(
            referenceId.count
        ).wireFormat + referenceId + epoch.dataRepresentation
    }
}

extension [DiMLS.ReferenceID: Bool]: @retroactive CBOREncodable {
    init(cborMap: [CBOR: CBOR]) throws {
        //a bit gross as we have to unpack types on each value

        let transformed: [(Data, Bool)] =
            try cborMap
            .map { key, value in
                guard case .byteString(let data) = key else {
                    throw CBORUsageError.incorrectDecodeType
                }
                guard case .boolean(let bool) = value else {
                    throw CBORUsageError.incorrectDecodeType
                }
                return (Data(data), bool)
            }

        self = try .init(
            transformed,
            uniquingKeysWith: { _, _ in
                throw CBORUsageError.duplicateKey
            })
    }
}
