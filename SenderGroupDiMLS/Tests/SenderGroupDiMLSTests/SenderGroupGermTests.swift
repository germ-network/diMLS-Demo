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
    let alex: TestClient<DiMLSPrototype<TieredCredential, MlsRsSendGroup>>
    let bob: DiMLSPrototype<TieredCredential, MlsRsSendGroup>
    let chris: DiMLSPrototype<TieredCredential, MlsRsSendGroup>

    private let bundle: TestBundle<DiMLSPrototype<TieredCredential, MlsRsSendGroup>>

    init() async throws {
        (bundle, alex) =
            try await TestBundle
            .create(mockCredentialFactory: TieredCredential.mock)
        bob = try .create(credential: .mock())
        chris = try .create(credential: .mock())
    }

    @Test func testGermDiMLSLifecycle() async throws {
        let alexGroup = try await alex.client.createGroup()

        let (_, bobKeyPackage) = try await bob.currentKeyPackage
        let (_, chrisKeyPackage) = try await chris.currentKeyPackage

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

        let (usedKeyPackage, groupArchive) = try await bob.process(
            diWelcome: bobWelcome,
            keyPackageId: nil
        )
    }

    //leave the tests in place for piecemeal adoption
    @Test func testHeaderEncryptionOnly() async throws {
        let alexGroup = try await alex.client.createGroup()

        let (_, bobKeyPackage) = try await bob.currentKeyPackage
        let (_, chrisKeyPackage) = try await chris.currentKeyPackage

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

        //Header encryption
        let (headerEncapsulated, headerEncryptedWelcome) = try await alexGroup.encrypt(
            controlMessage: .welcome(bobWelcome),
            recipientInfo: bobKeyPackage.credential.referenceId
        )

        let decrypted = try await bob.initDecrypt(
            cipherText: headerEncryptedWelcome,
            encapsulatedKey: headerEncapsulated,
            context: bobKeyPackage.credential.referenceId
        )

        //        let (usedKeyPackage, groupArchive) = try await bob.process(
        //            diWelcome: bobWelcome,
        //            keyPackageId: nil
        //        )
    }
}
