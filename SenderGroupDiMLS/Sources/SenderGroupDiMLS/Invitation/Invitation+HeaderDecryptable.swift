//
//  Invitation+HeaderDecryptable.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 1/2/26.
//

import DiMLS
import Foundation

extension DiMLSPrototype<TieredCredential, MlsRsSendGroup>: InvitationHeaderDecryptable {
    public func initDecrypt(
        cipherText: Data,
        encapsulatedKey: Data,
        context: Data
    ) throws -> (DiMLS.KeyPackageId, Data) {
        try mainInvitation.mlsInvitation.initDecrypt(
            cipherText: cipherText,
            encapsulatedKey: encapsulatedKey,
            context: context
        )
    }
}
