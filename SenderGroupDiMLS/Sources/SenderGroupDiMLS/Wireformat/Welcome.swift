//
//  Welcome.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 1/2/26.
//

import DiMLS
import Foundation

public struct DiPrototypeWelcome: Sendable {
    public let transmit: WireFormat
    //not transmitted
    public let recipientInitKeyData: Data
    public let epoch: UInt64  //which epoch this starts

    public struct WireFormat: Sendable, Codable {
        public let diGroupId: Data
        //DiGroupContext, except for the member set, which is already part of
        //the welcome
        public let removed: [DiGroupContext.Removed]
        public let mlsWelcome: Data
        //with a deterministic encoding, we can sign over the previous with
        //the MLS signing key
        public let signature: Data

    }

    private init(
        transmit: WireFormat,
        recipientInitKeyData: Data,
        epoch: UInt64
    ) {
        self.transmit = transmit
        self.recipientInitKeyData = recipientInitKeyData
        self.epoch = epoch
    }

    init(
        diGroupContext: DiGroupContext.Archive,
        mlsWelcome: Data,
        recipientInitKeyData: Data,
        epoch: UInt64
    ) {
        self.init(
            transmit: .init(
                diGroupId: diGroupContext.diGroupId,
                removed: diGroupContext.removed,
                mlsWelcome: mlsWelcome,
                //todo: fill in this signature
                signature: .init()
            ),
            recipientInitKeyData: recipientInitKeyData,
            epoch: epoch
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

extension DiPrototypeWelcome: DiWelcome {}

extension DiPrototypeWelcome: Archivable {
    public struct Archive: Codable, Sendable {
        public let transmit: WireFormat
        //not transmitted
        public let recipientInitKeyData: Data
        public let epoch: UInt64
    }

    public init(archive: Archive) throws {
        self.init(
            transmit: archive.transmit,
            recipientInitKeyData: archive.recipientInitKeyData,
            epoch: archive.epoch
        )
    }

    public var archive: Archive {
        .init(
            transmit: transmit,
            recipientInitKeyData: recipientInitKeyData,
            epoch: epoch
        )
    }
}

extension DiGroupContext.Removed {
    var formatForSigning: Data {
        UInt32(
            referenceId.count
        ).wireFormat + referenceId + epoch.dataRepresentation
    }
}
