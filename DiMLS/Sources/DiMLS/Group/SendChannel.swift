//
//  SendChannel.swift
//  DiMLS
//
//  Created by Mark @ Germ on 1/6/26.
//

import Foundation

public protocol SendChannel: Archivable {
    var archive: Archive { get throws }
    func encrypt(plaintext: Data, authenticating: Data) throws -> Data
}

public protocol PreSendChannel: Archivable {
    var archive: Archive { get throws }
}

public enum LazySendChannel<R: SendChannel, Q: PreSendChannel> {
    case ready(R)
    case queued(Q)

    public init(archive: Archive) throws {
        switch archive {
        case .ready(let archive):
            self = .ready(try .init(archive: archive))
        case .queued(let archive):
            self = .queued(try .init(archive: archive))
        }
    }
}

extension LazySendChannel: Archivable {
    public enum Archive: Sendable, Codable {
        case ready(R.Archive)
        case queued(Q.Archive)
    }

    public var archive: Archive {
        get throws {
            switch self {
            case .ready(let r):
                try .ready(r.archive)
            case .queued(let q):
                try .queued(q.archive)
            }
        }
    }
}
 
