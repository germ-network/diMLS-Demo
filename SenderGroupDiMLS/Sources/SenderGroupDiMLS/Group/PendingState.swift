//
//  PendingState.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 11/26/25.
//

import DiMLS
import Foundation
import os

//should have a validity invariant for pending state, which depends
//on both total state, and observed remote states

//remote state changes can make staged actions redundant, but should not come into conflict in ways that require user intervention

extension DiMLSPrototype.Group {
    class PendingState {
        var applicationRequestsNewKeyDistribution: Bool
        var pendingLocalOps: [DiMLS.ReferenceID: DiMLSOperations<C>]
        //this includes incorporating PCS updates
        var pendingFollowOps: [DiMLS.ReferenceID: DiMLSOperations<C>]

        static func create() -> PendingState {
            .init(
                applicationRequestsNewKeyDistribution: false,
                pendingLocalOps: [:],
                pendingFollowOps: [:]
            )
        }

        init(
            applicationRequestsNewKeyDistribution: Bool,
            pendingLocalOps: [DiMLS.ReferenceID: DiMLSOperations<C>],
            pendingFollowOps: [DiMLS.ReferenceID: DiMLSOperations<C>]
        ) {
            self.applicationRequestsNewKeyDistribution = applicationRequestsNewKeyDistribution
            self.pendingLocalOps = pendingLocalOps
            self.pendingFollowOps = pendingFollowOps
        }

        //MARK: Archive
        struct Archive: Sendable {
            let applicationRequestsNewKeyDistribution: Bool
            let pendingLocalOps: [DiMLS.ReferenceID: DiMLSOperations<C>]
            //this includes incorporating PCS updates
            let pendingFollowOps: [DiMLS.ReferenceID: DiMLSOperations<C>]
        }

        init(archive: Archive) {
            self.applicationRequestsNewKeyDistribution =
                archive.applicationRequestsNewKeyDistribution
            self.pendingLocalOps = archive.pendingLocalOps
            self.pendingFollowOps = archive.pendingFollowOps
        }

        var archive: Archive {
            .init(
                applicationRequestsNewKeyDistribution: applicationRequestsNewKeyDistribution,
                pendingLocalOps: pendingLocalOps,
                pendingFollowOps: pendingFollowOps
            )
        }
    }
}

extension DiMLSPrototype.Group.PendingState {
    var commitNeeded: Bool {
        applicationRequestsNewKeyDistribution || !pendingLocalOps.isEmpty
            || !pendingFollowOps.isEmpty
    }

    func stageAdd(member: DiMLS.CredentialedKeyPackage<C>) throws {
        //already staged conflicting op? we can just replace for now
        if let pendingOp = pendingLocalOps[member.credential.referenceId] {
            Logger(subsystem: "SenderGroupDiMLS", category: "validAdd")
                .notice("substituting a staged \(pendingOp.description)")
        }

        pendingLocalOps[member.credential.referenceId] = .add(member)
    }

    func stageDelete(member: C, epoch: UInt64) throws {
        //already staged conflicting op? we can just replace for now
        if let pendingOp = pendingLocalOps[member.referenceId] {
            Logger(subsystem: "SenderGroupDiMLS", category: "validAdd")
                .notice("substituting a staged \(pendingOp.description)")
        }
        pendingLocalOps[member.referenceId] = .delete(member, at: epoch)
    }
}
