//
//  GroupTypes.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 11/25/25.
//

import DiMLS
import Foundation

extension DiMLSPrototype.Group {
    //what do I know about their view, and what is in-flight state to them
    //doesn't yet store the first epoch they were added to
    final class RemoteState {
        var group: M.ReceiveGroup?
        //TODO: deconstruct a MLS group into Epochs
        var epochs: [Epoch]  //oldest to newest
        var lastKnownMyEpoch: EpochID?

        //in order oldest to newest
        var inFlightCommits: [MyCommit]

        static func new(welcomeMessage: Data, myEpoch: EpochID) -> Self {
            .init(
                group: nil,
                epochs: [],
                inFlightCommits: [
                    .init(
                        epoch: myEpoch,
                        commitMessage: welcomeMessage
                    )
                ]
            )
        }

        init(receiveGroup: M.ReceiveGroup.Archive) throws {
            self.group = try .init(archive: receiveGroup)
            self.epochs = []
            self.lastKnownMyEpoch = nil
            self.inFlightCommits = []
        }

        func queue(welcome: Data, myEpoch: EpochID) throws {
            guard inFlightCommits.isEmpty else {
                throw SenderGroupError.incorrectReceiveState
            }
            inFlightCommits = [.init(epoch: myEpoch, commitMessage: welcome)]
        }

        private init(
            group: M.ReceiveGroup?,
            epochs: [Epoch],
            lastKnownMyEpoch: EpochID? = nil,
            inFlightCommits: [MyCommit]
        ) {
            self.group = group
            self.epochs = epochs
            self.lastKnownMyEpoch = lastKnownMyEpoch
            self.inFlightCommits = inFlightCommits
        }

        //MARK: Archive
        init(archive: Archive) {
            self.epochs = archive.epochs
            self.lastKnownMyEpoch = archive.lastKnownMyEpoch
            self.inFlightCommits = archive.inFlightCommits
        }

        //TODO: actually need epoch archive
        struct Archive: Sendable {
            let epochs: [Epoch]  //oldest to newest
            let lastKnownMyEpoch: EpochID?

            //in order oldest to newest
            let inFlightCommits: [MyCommit]
        }

        var archive: Archive {
            .init(
                epochs: epochs,
                lastKnownMyEpoch: lastKnownMyEpoch,
                inFlightCommits: inFlightCommits
            )
        }
    }

    public struct Epoch: Sendable {
        let senderCredential: C
        let recipients: [ReferenceID: C]
        let epochCounter: EpochID

        let dependsOn: [ReferenceID: EpochID]

        //leafNode (for copying)

        //symmetric ratchet tree for receiving
        //can be a snapshot of a Vanilla MLS implementation operating in a
        //limited mode
        //this simplifies the dependencies as membership is static
        //and we can wall off the epoch-indexed storage mls-rs needs

        // should be an object type
    }

    struct EncryptOutput {
        let privateMessage: DiMLS.PrivateMessage<C>
        //application messages always follow a commit. let the application
        let commitEffect: CommitEffect?
    }

    //describe what was done but not the output
    //have separate API to get unack'd
    struct CommitEffect {
        let didIntroduceNewPubKey: Bool
        let localOps: [DiMLSOperations<C>]
        //need to annotate the causal dependencies as well
        let followOps: [DiMLSOperations<C>]
        let dependencies: [ReferenceID: UInt64]
    }

    struct MyCommit {
        let epoch: UInt64
        //could be an MLS welcome
        let commitMessage: Data
    }

    struct CommitInput {
        var proposals: Set<DiMLSOperations<C>>

        //psk's
        struct Dependency {
            let pskSource: ReferenceID
            let epoch: EpochID
        }
        var dependencies: [Dependency]

        var newSenderLeafNode: Bool

        init() {
            proposals = []
            dependencies = []
            newSenderLeafNode = false
        }

        private init(
            proposals: [DiMLSOperations<C>],
            dependencies: [Dependency],
            newSenderLeafNode: Bool
        ) {
            self.proposals = .init(proposals)
            self.dependencies = dependencies
            self.newSenderLeafNode = newSenderLeafNode
        }

        var basicInput: BasicMLSCommitInput {
            get throws {
                .init(
                    proposals: .init(proposals.map(\.basicOperation)),
                    //todo - need to get the actual bytes
                    dependencies: [],
                    newSenderLeafNode: newSenderLeafNode
                )
            }
        }
    }
}
