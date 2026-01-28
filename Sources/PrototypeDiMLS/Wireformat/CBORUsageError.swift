//
//  CBORUsageError.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 1/4/26.
//

import Foundation

enum CBORUsageError: Error {
    case incorrectDecodeType
    case unrecognizedEnum
    case duplicateKey
}

extension CBORUsageError: LocalizedError {
    var localizedDescription: String {
        switch self {
        case .incorrectDecodeType: "Incorrect CBOR decode type"
        case .unrecognizedEnum: "Unrecognized enum"
        case .duplicateKey: "Duplicate key"
        }
    }
}
