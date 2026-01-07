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
    public final class RemoteState {
        var group: M.ReceiveGroup?
        //TODO: deconstruct a MLS group into Epochs
        var epochs: [Epoch]  //oldest to newest
        var lastKnownMyEpoch: EpochID?

        //in order oldest to newest
        var inFlightCommits: InFlight?

        static func new(diWelcome: DiPrototypeWelcome) -> Self {
            .init(
                group: nil,
                epochs: [],
                inFlightCommits: .init(current: .welcome(diWelcome), previous: [])
            )
        }

        init(receiveGroup: M.ReceiveGroup.Archive) throws {
            self.group = try .init(archive: receiveGroup)
            self.epochs = []
            self.lastKnownMyEpoch = nil
            self.inFlightCommits = nil
        }

        func queue(diWelcome: DiPrototypeWelcome) throws {
            guard inFlightCommits == nil else {
                throw SenderGroupError.incorrectReceiveState
            }
            inFlightCommits = .init(current: .welcome(diWelcome), previous: [])
        }

        private init(
            group: M.ReceiveGroup?,
            epochs: [Epoch],
            lastKnownMyEpoch: EpochID? = nil,
            inFlightCommits: InFlight?
        ) {
            self.group = group
            self.epochs = epochs
            self.lastKnownMyEpoch = lastKnownMyEpoch
            self.inFlightCommits = inFlightCommits
        }

        //MARK: Archive
        public init(archive: Archive) throws {
            self.epochs = try archive.epochs.map { try .init(archive: $0) }
            self.lastKnownMyEpoch = archive.lastKnownMyEpoch
            self.inFlightCommits = try archive.inFlightCommits
                .map { try .init(archive: $0) }
        }

        func newLocal(commit: ControlMessageState) {
            let previousCurrent = inFlightCommits?.current
            var previousBacklog = inFlightCommits?.previous ?? []

            inFlightCommits = .init(
                current: commit,
                previous: previousBacklog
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

        init(
            senderCredential: C,
            recipients: [ReferenceID: C],
            epochCounter: EpochID,
            dependsOn: [ReferenceID: EpochID]
        ) {
            self.senderCredential = senderCredential
            self.recipients = recipients
            self.epochCounter = epochCounter
            self.dependsOn = dependsOn
        }

        public init(archive: Archive) throws {
            self.init(
                senderCredential: try .init(encoded: archive.senderCredential),
                recipients: try archive.recipients.mapValues { try .init(encoded: $0) },
                epochCounter: archive.epochCounter,
                dependsOn: archive.dependsOn
            )
        }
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

extension DiMLSPrototype.Group.RemoteState: Archivable {
    //TODO: actually need epoch archive
    public struct Archive: Sendable, Codable {
        let epochs: [DiMLSPrototype.Group.Epoch.Archive]  //oldest to newest
        let lastKnownMyEpoch: DiMLSPrototype.Group.EpochID?

        //in order oldest to newest
        let inFlightCommits: InFlight.Archive?
    }

    var archive: Archive {
        .init(
            epochs: epochs.map(\.archive),
            lastKnownMyEpoch: lastKnownMyEpoch,
            inFlightCommits: inFlightCommits?.archive
        )
    }
}

extension DiMLSPrototype.Group.RemoteState: RemoteStateInterface {
    public var receivedWelcome: Bool {
        group != nil
    }

    public func package(
        privateMessage: Data,
        epoch: UInt64,
        staplingCommit: Bool
    ) throws -> DiMLS.EncryptOutput {
        let inFlightCommits = try inFlightCommits.tryUnwrap
        let control = inFlightCommits.current

        //staple
        let body = {
            guard staplingCommit else {
                return privateMessage
            }

            let result = StapledMessage(
                appMessage: privateMessage,
                control: control.wireFormat
            ).encode(options: .init())

            return .init(result)
        }()

        let headerEncrypted = try control.headerEncrypt(
            privateMessage: body,
            interface: M.self
        )
        //

        let headerEncryptedControl = try control.headerEncrypt(
            privateMessage: .init(control.wireFormat.encode(options: .init())),
            interface: M.self
        )

        return .init(
            privateMessage: headerEncrypted,
            epoch: epoch,
            latestCommit: headerEncryptedControl,
            additionalCommits: inFlightCommits.previous
        )
    }
}

extension DiMLSPrototype.Group.Epoch: Archivable {
    public struct Archive: Codable, Sendable {
        let senderCredential: Data
        let recipients: [DiMLS.ReferenceID: Data]
        let epochCounter: DiMLS.EpochID
        let dependsOn: [DiMLS.ReferenceID: DiMLS.EpochID]

    }

    var archive: Archive {
        .init(
            senderCredential: senderCredential.encoded,
            recipients: recipients.mapValues(\.encoded),
            epochCounter: epochCounter,
            dependsOn: dependsOn
        )
    }
}
