//
//  PermissiveIdentityProvider.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 12/8/25.
//

import Foundation

//we use this when processing welcomes to allow the group to adjudicate
//only checks that we have a basic credential
class PermissiveIdentityProvider: IdentityProviderProtocol {
    func validateMember(
        signingIdentity: SigningIdentityFfi,
        timestamp: UInt64?,
        context: MemberValidationContextFfi
    ) throws {
        let _ = try signingIdentity.basicCredential().tryUnwrap
    }

    func validateExternalSender(
        signingIdentity: SigningIdentityFfi,
        timestamp: UInt64?,
        extensions: ExtensionListFfi?
    ) throws {
        throw MLSWrapperError.unsupported
    }

    func identity(
        signingIdentity: SigningIdentityFfi,
        extensions: ExtensionListFfi
    ) throws -> Data {
        try signingIdentity.basicCredential().tryUnwrap
    }

    func validSuccessor(
        predecessor: SigningIdentityFfi,
        successor: SigningIdentityFfi,
        extensions: ExtensionListFfi
    ) throws -> Bool {
        //still enforce basic credential expected
        let _ = try predecessor.basicCredential().tryUnwrap
        let _ = try successor.basicCredential().tryUnwrap
        return true
    }

    func supportedTypes() -> [UInt16] {
        [1]
    }
}
