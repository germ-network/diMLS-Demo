//
//  CommitInput.swift
//  DiMLS
//
//  Created by Mark @ Germ on 1/11/26.
//

extension DiMLS {
    struct CommitInput<C: DiMLSCredential> {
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

        //        var basicInput: BasicMLSCommitInput {
        //            get throws {
        //                .init(
        //                    proposals: .init(proposals.map(\.basicOperation)),
        //                    //todo - need to get the actual bytes
        //                    dependencies: [],
        //                    newSenderLeafNode: newSenderLeafNode
        //                )
        //            }
        //        }
    }
}
