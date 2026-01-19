//
//  WelcomeOutput.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 1/1/26.
//

import DistributedMLS
import Foundation

public struct ProtoWelcomeOutput<C: DiMLSCredential, M: SendGroupMLSInterface> {
    let diWelcome: DiPrototypeWelcome.WireFormat
    let sender: C
    let groupArchive: M.ReceiveGroup.Archive
    let welcomeEpoch: DiMLS.EpochID
    let appPrivateMessage: Data?  //still needs to be run through the synch ratchet
    //if diWelcome is nil, we should generate one
    public let keyedDependency: DiMLS.KeyedDependency?
}

extension ProtoWelcomeOutput: WelcomeOutputInterface {
    public var diGroupId: Data {
        diWelcome.diGroupId
    }

    public var senderReferenceId: DiMLS.ReferenceID {
        get throws {
            try C(encoded: groupArchive.sender).referenceId
        }
    }
}
