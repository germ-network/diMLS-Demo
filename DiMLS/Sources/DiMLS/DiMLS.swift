//
//  DiMLS.swift
//  DiMLS
//
//  Created by Mark @ Germ on 12/8/25.
//

import Foundation

public enum DiMLS {
    //like send group id
    public typealias ReferenceID = Data
    public typealias EpochID = UInt64

    ///mirrors (is a) MLS private message in that it has an encrypted
    ///application message and plaintext metadata and auth data
    ///This is an output of the ratchet tree for a given context, which is addressed to a specific snapshot
    ///of the collective group.
    public struct PrivateMessage<C: DiMLSCredential>: Sendable {
        let body: Data  //encoded MLS Private message
        let epoch: UInt64  //we may retry transmit after a later commit
        let sender: C
        let addressees: [C]

        public init(
            body: Data,
            epoch: UInt64,
            sender: C,
            addressees: [C]
        ) {
            self.body = body
            self.epoch = epoch
            self.sender = sender
            self.addressees = addressees
        }
    }

    public enum DecryptOutput {
        case control  //todo: type out the control plane message
        case application(plaintext: Data)
    }

    public struct EncryptOutput<C: DiMLSCredential>: Sendable {
        public let privateMessage: Data
        public let recipients: [C: [Data]]
    }

    public struct CredentialedKeyPackage<C: DiMLSCredential>: Hashable, Sendable {
        public let credential: C
        public let keyPackage: Data  // MLS Keypackage message

        public init(
            credential: C,
            keyPackage: Data
        ) {
            self.credential = credential
            self.keyPackage = keyPackage
        }
    }
}
