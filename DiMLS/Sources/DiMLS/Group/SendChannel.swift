//
//  SendChannel.swift
//  DiMLS
//
//  Created by Mark @ Germ on 1/6/26.
//

import Foundation

//not Archivable as it can't be initialized from a bare archive object
public protocol SendChannel {
    associatedtype Credential: DiMLSCredential
    associatedtype Archive: Sendable, Codable
    associatedtype IdentityProvider

    associatedtype Commit
    associatedtype Welcome

    func currentEpoch() -> UInt64

    init(archive: Archive, identityProvider: IdentityProvider) throws

    var archive: Archive { get throws }

    func commit(input: DiMLS.CommitInput<Credential>) throws -> (
        commitMessage: Commit,
        welcomes: [Welcome]
    )
    //packaging the encrypted app message with metadata can all be done
    //in the send channel
    func encrypt(plaintext: Data, authenticating: Data) throws -> [(
        Credential, DiMLS.EncryptOutput
    )]
}

public protocol PreSendChannel: Archivable {
    associatedtype Credential: DiMLSCredential
    var recipients: [DiMLS.ReferenceID: DiMLS.Participant<Credential>] { get }
    var archive: Archive { get throws }
}

public enum LazySendChannel<R: SendChannel> {
    case ready(R)
    case queued
    //serves as a mutex on snapshot of Q state
    case creating(Task<R.Archive, Error>)

    public init(
        archive: Archive,
        identityProvider: R.IdentityProvider
    ) throws {
        switch archive {
        case .ready(let archive):
            self = .ready(
                try .init(archive: archive, identityProvider: identityProvider)
            )
        case .queued:
            self = .queued
        }
    }

    var readyChannel: R {
        get throws {
            guard case .ready(let r) = self else {
                throw DiMLSError.sendGroupNotReady
            }
            return r
        }
    }
}

extension LazySendChannel {
    public enum Archive: Sendable, Codable {
        case ready(R.Archive)
        case queued
    }

    public var archive: Archive {
        get throws {
            switch self {
            case .ready(let r):
                try .ready(r.archive)
            case .queued:
                try .queued
            case .creating:
                try .queued
            }
        }
    }
}
