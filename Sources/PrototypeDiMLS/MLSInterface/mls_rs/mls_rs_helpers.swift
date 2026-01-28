//
//  mls_rs_helpers.swift
//  PrototypeDiMLS
//
//  Created by Mark @ Germ on 1/18/26.
//

extension ReceivedMessageFfi {
    var isProposal: Bool {
        if case .receivedProposal = self {
            true
        } else {
            false
        }
    }
}
