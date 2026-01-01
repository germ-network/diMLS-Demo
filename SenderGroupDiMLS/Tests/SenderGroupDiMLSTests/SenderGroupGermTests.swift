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
    @Test func testGermDiMLSLifecycle() async throws {
        let env = try TestEnvironment(
            type: DiMLSPrototype<TieredCredential, MlsRsSendGroup>.self,
            mockCredentialFactory: TieredCredential.mock
        )

        let alexGroup = try await env.alex.createGroup(diGroupId: nil)

        let (_, bobKeyPackage) = try await env.bob.currentKeyPackage
        let (_, chrisKeyPackage) = try await env.chris.currentKeyPackage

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
            encryptedAppWelcome.recipients[bobKeyPackage.credential]?
                .first?
                .asWelcome
        )

        let (usedKeyPackage, groupArchive) = try await env.bob.process(
            mlsWelcome: bobWelcome.mlsWelcome,
            keyPackageId: nil
        )
    }

}
