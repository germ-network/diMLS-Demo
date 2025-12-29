//
//  SenderGroupGermTests.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 12/16/25.
//

import Crypto
import Foundation
import SenderGroupDiMLS
import Testing

//ensure the API works for Germ additions of staple and header encrypt
//AppWelcome is transmitted over the wire
struct SendGroupGermTest {
    let bob: SenderInvitation<TieredCredential, MlsRsSendGroup>
    let chris: SenderInvitation<TieredCredential, MlsRsSendGroup>

    init() throws {
        bob = try .create(credential: .mock())
        chris = try .create(credential: .mock())
    }

    @Test func testGermDiMLSLifecycle() async throws {
        let alexGroup = try DiMLSPrototype<TieredCredential, MlsRsSendGroup>.create(
            myCredential: TieredCredential.mock()
        )

        let (bobKeyPackage, _) = try await bob.currentKeyPackage
        let (chrisKeyPackage, _) = try await chris.currentKeyPackage

        try await alexGroup.stageAdd(member: bobKeyPackage)
        try await alexGroup.stageAdd(member: chrisKeyPackage)

        //send an app message, committing the adds and letting alex tell
        //bob and chris about the group.
        let previousContext = SymmetricKey(size: .bits128).dataRepresentation
        let appWelcome = "Hi Bob and Chris".utf8Data

        let encryptedAppWelcome = try await alexGroup.encryptWithCommits(
            plaintext: appWelcome,
            authenticating: previousContext
        )

        //MARK: Transmit messages in 1:1
        //ask the object for the in-flight prerequisites
        #expect(encryptedAppWelcome.recipients.count == 2)
        let bobWelcome = try #require(
            encryptedAppWelcome.recipients[bobKeyPackage.credential]?.first
        )

        let (usedKeyPackage, groupArchive) = try await bob.process(
            mlsWelcome: bobWelcome,
            keyPackageId: nil
        )
    }

}
