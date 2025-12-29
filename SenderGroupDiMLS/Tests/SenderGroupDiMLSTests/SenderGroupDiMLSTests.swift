//
//  SenderGroupDiMLSTests.swift
//  LocalMLS
//
//  Created by Mark @ Germ on 11/25/25.
//

import Crypto
import Foundation
import SenderGroupDiMLS
import Testing

struct SendGroupTest {
    let alex: SenderInvitation<TieredCredential, MlsRsSendGroup>
    let bob: SenderInvitation<TieredCredential, MlsRsSendGroup>
    let chris: SenderInvitation<TieredCredential, MlsRsSendGroup>

    init() throws {
        alex = try .create(credential: .mock())
        bob = try .create(credential: .mock())
        chris = try .create(credential: .mock())
    }

    @Test func testDiMLSLifecycle() async throws {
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

        //MARK: Bob group setup
        let (usedKeyPackage, receivedAlexGroupArchive) = try await bob.process(
            mlsWelcome: bobWelcome,
            keyPackageId: nil
        )

        //we don't allow the application to proceed unless they can
        //obtain a keypackage for everyone in that group
        let (alexKeyPackage, _) = try await alex.currentKeyPackage

        //here the app uses the groupArchive groupId to determine this is its
        //first view of the total group, and constructs a bundle
        let bobDiGroup = try DiMLSPrototype<TieredCredential, MlsRsSendGroup>.create(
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
