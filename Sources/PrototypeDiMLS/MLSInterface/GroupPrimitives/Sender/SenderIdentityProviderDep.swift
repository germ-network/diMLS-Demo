//
//  SendGroupSenderIdentityProvider.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 12/14/25.
//

//
//  SendGroupSenderIdentityProvider.swift
//  LocalMLS
//
//  Created by Mark @ Germ on 11/26/25.
//

import Foundation

final class SenderIdentityProvider {
    var myCredential: Data
    var remoteParties: Set<Data>

    init(myCredential: Data, remoteParties: Set<Data>) {
        self.myCredential = myCredential
        self.remoteParties = remoteParties
    }
}

extension SenderIdentityProvider: IdentityProviderProtocol {
    func validateMember(
        signingIdentity: SigningIdentityFfi,
        timestamp: UInt64?,
        context: MemberValidationContextFfi
    ) throws {
        try isMember(
            basicCredential: signingIdentity.basicCredential().tryUnwrap
        )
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
        let basicPredecessor = try predecessor.basicCredential().tryUnwrap
        let basicSuccessor = try successor.basicCredential().tryUnwrap
        return basicSuccessor == basicPredecessor
    }

    //just basic credential
    public func supportedTypes() -> [UInt16] { [1] }

    private func isMember(basicCredential: Data) throws {
        guard myCredential == basicCredential || remoteParties.contains(basicCredential) else {
            throw MLSWrapperError.notMember
        }
    }
}
