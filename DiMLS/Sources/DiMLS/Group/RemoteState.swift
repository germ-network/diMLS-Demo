//
//  RemoteState.swift
//  DiMLS
//
//  Created by Mark @ Germ on 1/3/26.
//

import Foundation

public protocol RemoteStateInterface {
    //package
    func package(
        privateMessage: Data,
        epoch: UInt64,
        staplingCommit: Bool
    ) throws -> DiMLS.EncryptOutput

    var receivedWelcome: Bool { get }
}
