//
//  Group+HeaderEncryptable.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 1/2/26.
//

import DiMLS
import Foundation

//extension DiMLSPrototype.Group: GroupHeaderEncryptable {
//    public func encrypt(privateMessage: Data, epoch: UInt64) throws -> Data {
//        throw SenderGroupError.notImplemented
//    }
//
//    public func encrypt(
//        controlMessage: ControlMessage,
//        recipientInfo: DiMLS.ReferenceID
//    ) throws -> (
//        encapsulated: Data,
//        ciphertext: Data,
//    ) {
//        switch controlMessage {
//        case .welcome(let diPrototypeWelcome):
//            try M.initEncrypt(
//                plainText: JSONEncoder().encode(diPrototypeWelcome.transmit),
//                info: recipientInfo,
//                keyData: diPrototypeWelcome.recipientInitKeyData,
//                authenticating: .init()
//            )
//        case .commit(let diPrototypeCommit):
//            throw SenderGroupError.notImplemented
//        }
//    }
//
//    public func decrypt(privateMessage: Data, sender: DiMLS.ReferenceID) throws -> Data {
//        throw SenderGroupError.notImplemented
//    }
//}
