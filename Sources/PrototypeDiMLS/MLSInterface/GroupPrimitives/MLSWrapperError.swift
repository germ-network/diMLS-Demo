//
//  MLSWrapperError.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 10/27/25.
//

import Foundation

public enum MLSWrapperError: Error {
    case incorrectGroupId
    case duplicateInsert
    case noResults
    case multipleResults
    case groupStateMissing
    case storageMissing
    case unexpectedInputLength
    case missingWelcome
    case missingKeyPackage
    case notBasicCredential
    case notMember
    case notImplemented
    case unsupported
}

extension MLSWrapperError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .incorrectGroupId: "incorrect Group Id"
        case .duplicateInsert: "duplicate Insert"
        case .noResults: "no Results"
        case .multipleResults: "multiple Results"
        case .groupStateMissing: "group state missing"
        case .storageMissing: "storage missing"
        case .unexpectedInputLength: "unexpected Input Length"
        case .missingWelcome: "missing Welcome"
        case .missingKeyPackage: "missing Key Package"
        case .notBasicCredential: "not Basic Credential"
        case .notMember: "not Member"
        case .notImplemented: "not Implemented"
        case .unsupported: "unsupported"
        }
    }
}
