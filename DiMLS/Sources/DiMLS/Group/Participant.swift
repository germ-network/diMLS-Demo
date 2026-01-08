//
//  Participant.swift
//  DiMLS
//
//  Created by Mark @ Germ on 1/7/26.
//

import Foundation

//exists for clients to reason about
extension DiMLS {
    public enum Participant<Credential: DiMLSCredential> {
        case credential(Credential)
        case referenceId(DiMLS.ReferenceID)
    }
}
