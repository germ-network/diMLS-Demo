//
//  HeaderEncryption.swift
//  DiMLS
//
//  Created by Mark @ Germ on 1/2/26.
//

import Foundation

//internally keeps state of keys per epoch and method
//(can be an init key for welcomes

//a group object can optionally conform to this protocol
public protocol GroupHeaderEncryptable: Actor {
    associatedtype ControlMessage: DiControlMessage
    func encrypt(privateMessage: Data, epoch: UInt64) throws -> Data

    func encrypt(
        controlMessage: ControlMessage,
        recipientInfo: DiMLS.ReferenceID
    ) throws -> (
        encapsulated: Data,
        ciphertext: Data,
    )
    //presumes from the transport channel can infer either what sender
    //or what invitation to
    func decrypt(privateMessage: Data, sender: DiMLS.ReferenceID) throws -> Data
}

public protocol InvitationHeaderDecryptable: Actor {
    func initDecrypt(
        cipherText: Data,
        encapsulatedKey: Data,
        context: Data
    ) throws -> (DiMLS.KeyPackageId, Data)
}
