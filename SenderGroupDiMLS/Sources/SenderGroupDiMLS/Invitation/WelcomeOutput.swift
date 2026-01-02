//
//  WelcomeOutput.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 1/1/26.
//

import DiMLS
import Foundation

public struct WelcomeOutput<M: SendGroupMLSInterface>: Sendable {
    let groupArchive: M.ReceiveGroup.Archive
    let sender: DiMLS.ReferenceID
    let recipients: Set<DiMLS.ReferenceID>
}
