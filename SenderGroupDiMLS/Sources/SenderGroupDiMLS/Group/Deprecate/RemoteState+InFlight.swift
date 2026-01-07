//
//  RemoteState+InFlight.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 1/3/26.
//

import DiMLS
import Foundation

extension DiMLSPrototype.Group.RemoteState {
    struct InFlight {
        let current: ControlMessageState
        //can just header encrypt these
        let previous: [DiMLS.EpochCommit]
    }
}

extension DiMLSPrototype.Group.RemoteState.InFlight: Archivable {
    public init(archive: Archive) throws {
        self.init(
            current: try .init(
                archive: archive.current
            ),
            previous: archive.previous
        )
    }

    public struct Archive: Sendable, Codable {
        let current: ControlMessageState.Archive
        //can just header encrypt these
        let previous: [DiMLS.EpochCommit]

    }

    var archive: Archive {
        .init(
            current: current.archive,
            previous: previous
        )
    }
}
