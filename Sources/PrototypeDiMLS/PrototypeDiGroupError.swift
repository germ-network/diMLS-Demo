//
//  SenderGroupError.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 10/27/25.
//

import Foundation

public enum PrototypeDiGroupError: Error {
    case unsupported
    case notImplemented
    case duplicateCredentialRestore
    case incorrectSendState
    case incorrectReceiveState
    //operations
    case addExistingMember
    case reAddNotAllowed
    case notCurrentMember
    case missingRecipientState
    case duplicateMember
    case decryptFallthrough
    case generic(String)
}

extension PrototypeDiGroupError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .unsupported: "Unsupported"
        case .notImplemented: "Not Implemented"
        case .duplicateCredentialRestore: "Duplicate Credential Restore"
        case .incorrectSendState: "Incorrect send state"
        case .incorrectReceiveState: "Incorrect receive state"
        case .addExistingMember: "Add Existing Member"
        case .reAddNotAllowed: "Re-Add Not Allowed"
        case .notCurrentMember: "Not Current Member"
        case .missingRecipientState: "Missing Recipient State"
        case .duplicateMember: "Duplicate Member"
        case .decryptFallthrough: "Decrypt fallthrough"
        case .generic(let string): "Generic: \(string)"
        }
    }
}

enum LMLSHistoryError: Error {
    case sendGroupMissing
    case epochMissing
    case invalidMember
}

extension LMLSHistoryError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .sendGroupMissing: "The send group is missing"
        case .epochMissing: "The epoch is missing"
        case .invalidMember: "The member is invalid"
        }
    }
}
