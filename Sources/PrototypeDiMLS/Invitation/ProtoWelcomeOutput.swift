//
//  WelcomeOutput.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 1/1/26.
//

import DistributedMLS
import Foundation

extension DiMLSPrototype.Group {
    public struct ProtoWelcomeOutput {
        public let diWelcome: DiPrototypeWelcome.WireFormat
        public let sender: C
        let groupArchive: Receiver.Archive
        let welcomeEpoch: DiMLS.EpochID
        public let appPrivateMessage: Data?  //still needs to be run through the synch ratchet
        //if diWelcome is nil, we should generate one
        public let keyedDependency: DiMLS.KeyedDependency?
    }
}

extension DiMLSPrototype.Group.ProtoWelcomeOutput: WelcomeOutputInterface {
    public var diGroupId: Data {
        diWelcome.diGroupId
    }

    public var senderReferenceId: DiMLS.ReferenceID {
        get throws {
            try C(encoded: groupArchive.mlsGroup.sender).referenceId
        }
    }

    public var membershipEpoch: DiMLS.TotalGroup<C>.Membership.Epoch {
        get throws {
            let dependencies: [DiMLS.ReferenceID: DiMLS.EpochID] = {
                if let dependency = diWelcome.dependency {
                    [dependency.pskSource: dependency.epoch]
                } else {
                    [:]
                }
            }()

            return .init(
                epoch: welcomeEpoch,
                senderCredential: try C(encoded: groupArchive.mlsGroup.sender),
                newDependencies: dependencies,
                baseDependencies: dependencies
            )
        }
    }
}
