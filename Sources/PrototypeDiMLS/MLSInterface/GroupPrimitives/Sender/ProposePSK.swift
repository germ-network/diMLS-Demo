//
//  ProposePSK.swift
//  PrototypeDiMLS
//
//  Created by Mark @ Germ on 1/18/26.
//

import Foundation

extension GroupFfi {
    func propose(
        psk: BasicMLSCommitInput.IdentifiedPSK,
        managedStore: ManagedPreSharedKeyStore
    ) throws {
        try managedStore.insert(
            keyId: psk.id,
            key: psk.key
        )

        let pskProposal =
            try proposeExternalPsk(
                pskId: psk.id,
                authenticatedData: .init()
            )
        let pskResult =
            try processIncomingMessage(message: pskProposal)
        assert(pskResult.isProposal)

    }
}
