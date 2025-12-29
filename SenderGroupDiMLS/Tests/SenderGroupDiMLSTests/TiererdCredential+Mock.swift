//
//  TiererdCredential+Mock.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 12/14/25.
//

import Crypto
import Foundation
import SenderGroupDiMLS

extension TieredCredential {
    static func mock() -> Self {
        .init(
            referenceId: SymmetricKey(size: .bits128).dataRepresentation,
            mutableId: SymmetricKey(size: .bits128).dataRepresentation
        )
    }
}

extension ContiguousBytes {
    public var dataRepresentation: Data {
        withUnsafeBytes {
            Data(Array($0))
        }
    }
}
