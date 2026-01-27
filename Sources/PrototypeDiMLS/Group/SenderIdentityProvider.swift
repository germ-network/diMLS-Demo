//
//  PrototypeSenderView.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 1/14/26.
//

import DistributedMLS
import Foundation

extension DiMLS.TotalGroup {
    public final class PrototypeSenderView {
        let myReferenceId: DiMLS.ReferenceID
        let diGroupState: DiMLS.TotalGroup<Credential>

        init(
            myReferenceId: DiMLS.ReferenceID,
            totalGroup: DiMLS.TotalGroup<Credential>
        ) {
            self.myReferenceId = myReferenceId
            self.diGroupState = totalGroup
        }
    }
}

extension DiMLS.TotalGroup.PrototypeSenderView: IdentityProviderProtocol {
    public func validateMember(
        signingIdentity: SigningIdentityFfi,
        timestamp: UInt64?,
        context: MemberValidationContextFfi
    ) throws {
        try isMember(
            basicCredential: signingIdentity.basicCredential().tryUnwrap
        )
    }

    public func validateExternalSender(
        signingIdentity: SigningIdentityFfi,
        timestamp: UInt64?,
        extensions: ExtensionListFfi?
    ) throws {
        throw MLSWrapperError.unsupported
    }

    public func identity(
        signingIdentity: SigningIdentityFfi,
        extensions: ExtensionListFfi
    ) throws -> Data {
        try signingIdentity.basicCredential().tryUnwrap
    }

    public func validSuccessor(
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
        let credential = try Credential(encoded: basicCredential)

        let referenceId = credential.referenceId

        guard referenceId == myReferenceId else {
            throw MLSWrapperError.notMember
        }

        let membership = try diGroupState.members[referenceId].tryUnwrap
        //if not joined, accept any credential
        switch membership {
        case .invited, .known:  //allow any
            return
        case .claimed(let epochs):
            let credentials = epochs.map(\.senderCredential)
            guard credentials.contains(credential) else {
                throw MLSWrapperError.notMember
            }
        }
    }
}
