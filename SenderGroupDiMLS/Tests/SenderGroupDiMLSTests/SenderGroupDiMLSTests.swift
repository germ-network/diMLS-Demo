//
//  SenderGroupDiMLSTests.swift
//  LocalMLS
//
//  Created by Mark @ Germ on 11/25/25.
//

import Crypto
import DiMLS
import Foundation
import SenderGroupDiMLS
import Testing

struct TestEnvironment<C: DiMLS.Client> {
    let alex: C
    let bob: C
    let chris: C

    init(
        type: C.Type,
        mockCredentialFactory: (() -> C.Credential)
    ) throws {
        alex = try C.create(credential: mockCredentialFactory())
        bob = try C.create(credential: mockCredentialFactory())
        chris = try C.create(credential: mockCredentialFactory())
    }
}

struct SendGroupTest {
    @Test func testDiMLSLifecycle() async throws {
        let env = try TestEnvironment(
            type: DiMLSPrototype<TieredCredential, MlsRsSendGroup>.self,
            mockCredentialFactory: TieredCredential.mock
        )

        let alexGroup = try await env.alex.createGroup()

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
            encryptedAppWelcome.recipients[bobKeyPackage.credential]?.first
        )

        //MARK: Bob group setup
        let (usedKeyPackage, receivedAlexGroupArchive) = try await env.bob.process(
            mlsWelcome: bobWelcome,
            keyPackageId: nil
        )

        //we don't allow the application to proceed unless they can
        //obtain a keypackage for everyone in that group
        let (_, alexKeyPackage) = try await env.alex.currentKeyPackage

        //here the app uses the groupArchive groupId to determine this is its
        //first view of the total group, and constructs a bundle
        let bobDiGroup = try await env.bob.create(
            receivedGroup: receivedAlexGroupArchive,
            keyPackages: [
                alexKeyPackage.credential.referenceId: alexKeyPackage.keyPackage,
                chrisKeyPackage.credential.referenceId: chrisKeyPackage.keyPackage,
            ],
            diMlsWelcome: .init(
                bundleId: SymmetricKey(size: .bits128).dataRepresentation,
                previouslyRemoved: [],
                appContext: .init()
            )
        )

        #expect(await bobDiGroup.totalGroup.count == 3)

        //bob lazily constructs his send group based on what he's observed of the total group
        let bobJoinMessage = "Hello all (Alex and Chris) from Bob"
        let encryptedBobJoin = try await bobDiGroup.encryptWithCommits(
            plaintext: bobJoinMessage.utf8Data,
            authenticating: .init()
        )

    }
}

extension String {
    var utf8Data: Data {
        Data(utf8)
    }
}

protocol TestableCredential: DiMLSCredential {
    static func mock() -> Self
}

extension TieredCredential: TestableCredential {}
