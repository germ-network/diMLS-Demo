//
//  Invitation+HeaderDecryptable.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 1/2/26.
//

import DistributedMLS
import Foundation
import SwiftCBOR

extension DiMLSPrototype {
    func initDecrypt(
        headerEncrypted: Data,
        keyPackageId: DiMLS.KeyPackageId?
    ) throws -> (
        DiMLS.KeyPackageId,
        Data
    ) {
        try initDecrypt(
            combinedHPKE: try .init(cbor: headerEncrypted),
            context: credential.referenceId,
            keyPackageId: keyPackageId
        )
    }

    private func initDecrypt(
        combinedHPKE: CombinedHPKE,
        context: Data,
        keyPackageId: DiMLS.KeyPackageId?
    ) throws -> (DiMLS.KeyPackageId, Data) {
        try mainInvitation.mlsInvitation
            .initDecrypt(
                combinedHPKE: combinedHPKE,
                context: context,
                keyPackageId: keyPackageId
            )
    }
}
