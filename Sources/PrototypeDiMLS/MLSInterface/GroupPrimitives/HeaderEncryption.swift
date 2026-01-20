//
//  HeaderEncryption.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 1/15/26.
//

import Crypto
import Foundation

extension GroupFfi {
    func exportKey(
        width: UInt64,
        label: Data,
        context: Data,
    ) throws -> SymmetricKey {
        guard width >= 32 else {
            throw PrototypeDiGroupError.generic("too few bytes of entropy")
        }
        return .init(
            data: try exportSecret(
                label: label,
                context: context,
                len: width
            )
        )
    }
}
