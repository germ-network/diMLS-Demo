//
//  SignatureKeyFfi.swift
//  SenderGroupDiMLS
//
//  Created by mark-germ on 10/27/25.
//

import Crypto
import DistributedMLS
import Foundation

extension SignatureKeypairFfi {
    init(curve25519PrivateKeyBytes: Data) throws {
        guard curve25519PrivateKeyBytes.count == 32 else {
            throw MLSWrapperError.unexpectedInputLength
        }
        let privateKey = try Curve25519.Signing.PrivateKey(
            rawRepresentation: curve25519PrivateKeyBytes)
        let publicKeyBytes = privateKey.publicKey.rawRepresentation

        self.init(
            cipherSuite: .curve25519ChaCha,
            publicKey: .init(bytes: publicKeyBytes),
            secretKey: .init(bytes: curve25519PrivateKeyBytes + publicKeyBytes)
        )
    }

    //the secret key as 32 bytes only, not the 32 + 32 private + public format
    var curve25519PrivateKeyData: Data {
        get throws {
            let bytes = secretKey.bytes
            guard bytes.count == 64 else {  //TODO, consider multiple suites
                throw MLSWrapperError.unexpectedInputLength
            }
            return bytes[0..<32]
        }
    }
}
