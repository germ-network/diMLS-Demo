//
//  InvitationIdentityProvider.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 10/28/25.
//

import Foundation

typealias ClientID = Data
//simple identity provider
public class InvitationIdentityProvider {
    let myClientId: ClientID
    var newMembers: Set<ClientID> = []

    init(myClientId: ClientID) {
        self.myClientId = myClientId
    }
}

extension InvitationIdentityProvider: IdentityProviderProtocol {
    public func validateMember(
        signingIdentity: SigningIdentityFfi,
        timestamp: UInt64?,
        context: MemberValidationContextFfi
    ) throws(IdentityProviderError) {
        guard let evaluateClientId = signingIdentity.basicCredential() else {
            throw .signingIdentityMissingCredential
        }
        if evaluateClientId == myClientId {
            return
        }

        switch context {
        case .forNewGroup: return
        case .forCommit:
            guard newMembers.contains(evaluateClientId) else {
                throw .notCurrentIdentity
            }
            return
        case .none:
            throw .notCurrentIdentity
        }
    }

    public func validateExternalSender(
        signingIdentity: SigningIdentityFfi,
        timestamp: UInt64?,
        extensions: ExtensionListFfi?
    ) throws(IdentityProviderError) {
        throw .notSupported
    }

    public func identity(
        signingIdentity: SigningIdentityFfi,
        extensions: ExtensionListFfi
    ) throws(IdentityProviderError) -> Data {
        guard let credential = signingIdentity.basicCredential() else {
            throw .signingIdentityMissingCredential
        }
        return credential
    }

    public func validSuccessor(
        predecessor: SigningIdentityFfi,
        successor: SigningIdentityFfi,
        extensions: ExtensionListFfi
    ) throws(IdentityProviderError) -> Bool {
        throw .notSucceedingCurrent
    }

    //just basic credential
    public func supportedTypes() -> [UInt16] { [1] }

}

public enum IdentityProviderError: Error {
    case nonEmptyInit
    case signingIdentityMissingCredential
    case notSucceedingCurrent
    case missingConfirmed
    case duplicateCredential
    case notCurrentIdentity
    case missingRemoteIdentity
    case notSupported
}

extension IdentityProviderError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .nonEmptyInit: "Tried to init a nonempty history"
        case .signingIdentityMissingCredential: "Signing Identity missing credential"
        case .notSucceedingCurrent: "Suceeding credential doesn't match the current one"
        case .missingConfirmed: "Missing Confirmed credential"
        case .duplicateCredential: "Duplicate successor"
        case .notCurrentIdentity: "Not a current identity"
        case .missingRemoteIdentity: "Missing Remote Identity"
        case .notSupported: "Not Supported"
        }
    }
}
