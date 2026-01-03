//
//  ControlMessages.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 12/30/25.
//

import DiMLS
import Foundation

///State mutations requried to process a subsequent applicaton message.

public enum ControlMessage: Sendable {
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
}

extension ControlMessage: DiControlMessage {
    public var epoch: UInt64 {
        switch self {
        case .welcome(let diPrototypeWelcome):
            diPrototypeWelcome.epoch
        case .commit(let diPrototypeCommit):
            diPrototypeCommit.epoch
        }
    }
}

extension ControlMessage: Archivable {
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

extension DiGroupContext {
    convenience init(
        prototypeWelcome: DiPrototypeWelcome,
        members: Set<DiMLS.ReferenceID>
    ) {
        self.init(
            archive: .init(  //use archive format
                diGroupId: prototypeWelcome.transmit.diGroupId,
                members: members,
                removed: prototypeWelcome.transmit.removed
            )
        )
    }
}
