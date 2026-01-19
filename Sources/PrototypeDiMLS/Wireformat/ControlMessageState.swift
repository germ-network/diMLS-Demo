//
//  ControlMessages.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 12/30/25.
//

import DistributedMLS
import Foundation
import SwiftCBOR

///State mutations requried to process a subsequent applicaton message.

public enum ControlMessageState: Sendable {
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

    public var epoch: DiMLS.EpochID {
        switch self {
        case .welcome(let diPrototypeWelcome):
            diPrototypeWelcome.epoch
        case .commit(let diPrototypeCommit):
            diPrototypeCommit.epoch
        }
    }

    func headerEncrypt<M: SendGroupMLSInterface>(
        privateMessage: Data,
        interface: M.Type
    ) throws -> Data {
        switch self {
        case .welcome(let diPrototypeWelcome):
            try diPrototypeWelcome
                .headerEncrypt(
                    privateMessage: privateMessage,
                    interface: M.self
                )
        case .commit(let diPrototypeCommit):
            try diPrototypeCommit
                .headerEncrypt(privateMessage: privateMessage)
        }
    }

    var wireFormat: WireFormat {
        switch self {
        case .welcome(let diPrototypeWelcome):
            .welcome(diPrototypeWelcome.wireFormat)
        case .commit(let diPrototypeCommit):
            .commit(diPrototypeCommit.wireFormat)
        }
    }

    enum WireFormat {
        case welcome(DiPrototypeWelcome.WireFormat)
        case commit(DiPrototypeCommit.WireFormat)
    }

    var epochCommit: DiMLS.EpochCommit {
        .init(
            epoch: epoch,
            commit: .init(wireFormat.encode(options: .init()))
        )
    }
}

extension ControlMessageState.WireFormat: CBOREncodable {

    public func encode(options: SwiftCBOR.CBOROptions) -> [UInt8] {
        toCBOR(options: options).encode()
    }

    public func toCBOR(options: SwiftCBOR.CBOROptions) -> SwiftCBOR.CBOR {
        switch self {
        case .welcome(let diPrototypeWelcome):
            [.simple(0), diPrototypeWelcome.toCBOR(options: options)]
        case .commit(let diPrototypeCommit):
            [.simple(1), diPrototypeCommit.toCBOR(options: options)]
        }
    }

    init(cbor: Data) throws {
        let decoded = try CBOR.decode(.init(cbor))
        guard case .array(let array) = decoded else {
            throw CBORUsageError.incorrectDecodeType
        }
        try self.init(array: array)
    }

    init(array: [CBOR]) throws {
        guard array.count == 2 else {
            throw CBORUsageError.incorrectDecodeType
        }
        guard case .simple(let byte) = array[0] else {
            throw CBORUsageError.incorrectDecodeType
        }
        guard case .array(let body) = array[1] else {
            throw CBORUsageError.incorrectDecodeType
        }
        switch byte {
        case 0: self = .welcome(try .init(intermediateCbor: .init(body)))
        case 1: self = .commit(try .init(intermediateCbor: .init(body)))
        default: throw CBORUsageError.unrecognizedEnum
        }
    }
}

//extension ControlMessageState: DiControlMessage {}

extension ControlMessageState: Archivable {
    public enum Archive: Codable, Sendable {
        case welcome(DiPrototypeWelcome.Archive)
        case commit(DiPrototypeCommit.Archive)
    }

    public init(archive: Archive) throws {
        switch archive {
        case .welcome(let archive):
            self = .welcome(try .init(archive: archive))
        case .commit(let archive):
            self = .commit(try .init(archive: archive))
        }
    }

    var archive: Archive {
        switch self {
        case .welcome(let diPrototypeWelcome):
            .welcome(diPrototypeWelcome.archive)
        case .commit(let diPrototypeCommit):
            .commit(diPrototypeCommit)
        }
    }
}

extension DiGroupState {
    convenience init(
        diWelcome: DiPrototypeWelcome.WireFormat,
        members: [DiMLS.ReferenceID: DiGroupState.Membership.Archive]
    ) throws {
        try self.init(
            archive: .init(  //use archive format
                //                diGroupId: diWelcome.diGroupId,
                members: members,
            )
        )
    }
}
