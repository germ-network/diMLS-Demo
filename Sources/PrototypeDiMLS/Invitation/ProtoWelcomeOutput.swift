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
        public let recipients: [C]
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

    public func membershipEpoch(
        myCredential: C
    ) throws -> DiMLS.TotalGroup<C>.Membership.Epoch {

        var recipientsAcks = recipients.map {
            DiMLS.TotalGroup.Membership.Epoch
                .Recipient(
                    credential: $0,
                    acknowledged: $0 == myCredential
                )
        }

        let dependencies: [DiMLS.ReferenceID: DiMLS.EpochID] = {
            if let dependecy = diWelcome.dependency {
                return [dependecy.pskSource: dependecy.epoch]
            } else {
                return [:]
            }
        }()

        return .init(
            epoch: welcomeEpoch,
            senderCredential: try C(encoded: groupArchive.mlsGroup.sender),
            recipients: recipientsAcks,
            keyedDependency: keyedDependency,
            newDependencies: dependencies,
            baseDependencies: dependencies
        )
    }
}
