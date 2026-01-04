//
//  WelcomeOutput.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 1/1/26.
//

import DiMLS
import Foundation

public struct ProtoWelcomeOutput<M: SendGroupMLSInterface>: Sendable {
    let diWelcome: DiPrototypeWelcome.WireFormat
    let groupArchive: M.ReceiveGroup.Archive
    let appPrivateMessage: Data?  //still needs to be run through the synch ratchet
}
