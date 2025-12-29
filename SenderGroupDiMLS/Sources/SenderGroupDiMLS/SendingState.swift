//
//  SendingState.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 12/29/25.
//

import Foundation

//if we lazily construct a group then we have a pre-construction
//state where we queue up
extension DiMLSPrototype {
    enum SendingState {
        case queued([Data])
        case group(M.SenderGroup)
        
        var asGroup: M.SenderGroup {
            get throws {
                guard case .group(let group) = self else {
                    throw SenderGroupError.incorrectSendState
                }
                return group
            }
        }
        
        var asQueued: [KeyPackageFfi] {
            get throws {
                guard case .queued(let keyPackageDatum) = self else {
                    throw SenderGroupError.incorrectSendState
                }
                
                return try keyPackageDatum
                    .map{ try MessageFfi(bytes: $0).intoKeyPackage() }
            }
        }
    }
}

extension DiMLSPrototype.SendingState {
    enum Archive: Sendable, Codable {
        case queued([Data])
        case group(M.SenderGroup.Archive)
    }
    
    var archive: Archive {
        get throws {
            switch self {
            case .queued(let array):
                    .queued(array)
            case .group(let senderGroup):
                    .group(try senderGroup.archive)
            }
        }
    }
    
    init(archive: Archive) throws {
        switch archive {
        case .queued(let array):
            self = .queued(array)
        case .group(let archive):
            self = .group(try .init(archive: archive))
        }
    }
}
