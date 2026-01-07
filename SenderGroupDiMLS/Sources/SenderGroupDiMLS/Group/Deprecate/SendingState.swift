//
//  SendingState.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 12/29/25.
//

import DiMLS
import Foundation

//if we lazily construct a group then we have a pre-construction
//state where we queue up
extension DiMLSPrototype.Group.Sender {
    enum State {
        case queued([DiMLS.ReferenceID: Data])
        case group(M.SenderGroup)

        var asGroup: M.SenderGroup {
            get throws {
                guard case .group(let group) = self else {
                    throw SenderGroupError.incorrectSendState
                }
                return group
            }
        }

        var asQueued: [DiMLS.ReferenceID: Data] {
            get throws {
                guard case .queued(let keyPackageDatum) = self else {
                    throw SenderGroupError.incorrectSendState
                }

                return keyPackageDatum
            }
        }
    }
}

extension DiMLSPrototype.Group.Sender.State: Archivable {
    enum Archive: Sendable, Codable {
        case queued([DiMLS.ReferenceID: Data])
        case group(M.SenderGroup.Archive)
    }

    var archive: Archive {
        get throws {
            switch self {
            case .queued(let map):
                .queued(map)
            case .group(let senderGroup):
                .group(try senderGroup.archive)
            }
        }
    }

    init(archive: Archive) throws {
        switch archive {
        case .queued(let map):
            self = .queued(map)
        case .group(let archive):
            self = .group(try .init(archive: archive))
        }
    }
}
