//
//  Error.swift
//  DiMLS
//
//  Created by Mark @ Germ on 1/4/26.
//

import Foundation

enum DiMLSError: Error {
    case missingRemoteState
}

extension DiMLSError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .missingRemoteState: "Missing remote state"
        }
    }
}
