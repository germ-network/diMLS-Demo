//
//  MlsMessageInterface.swift
//  PrototypeDiMLS
//
//  Created by Mark @ Germ on 1/19/26.
//

import Foundation

//just use the exported interface to begin with
public protocol MlsMessageInterface: MessageFfiProtocol {

}

extension MessageFfi: MlsMessageInterface {}

enum PrivateMessageContentType: UInt8 {
    case application = 1
    case proposal
    case commit
}
