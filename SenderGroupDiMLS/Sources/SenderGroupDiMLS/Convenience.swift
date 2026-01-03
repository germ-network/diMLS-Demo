//
//  ConvenienceError.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 11/25/25.
//

import Foundation

typealias MLSGroupId = Data

extension Optional {
    var tryUnwrap: Wrapped {
        get throws {
            guard let self else {
                throw ConvenienceError.missingOptional("\(Wrapped.self)")
            }
            return self
        }
    }

    func tryUnwrap(_ error: Error) throws -> Wrapped {
        guard let self else { throw error }
        return self
    }
}

enum ConvenienceError: Error {
    case missingOptional(String)
}

extension ConvenienceError: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .missingOptional(let type): "Expected to find an optional \(type), but didn't."
        }
    }
}

extension String {
    var utf8Data: Data {
        Data(utf8)
    }
}
