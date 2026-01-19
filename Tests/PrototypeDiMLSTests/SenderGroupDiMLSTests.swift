//
//  SenderGroupDiMLSTests.swift
//  LocalMLS
//
//  Created by Mark @ Germ on 11/25/25.
//

import Crypto
import DistributedMLS
import Foundation
import PrototypeDiMLS
import Testing

struct SendGroupTest {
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

    @Test func testDiMLSLifecycle() async throws {
        let (_, bobKeyPackage) = try await bob.currentKeyPackage
        let (_, chrisKeyPackage) = try await chris.currentKeyPackage

        let alexGroup = try await alex.client.createGroup()
        try await alexGroup.stageAdd(member: bobKeyPackage)
        try await alexGroup.stageAdd(member: chrisKeyPackage)

        //send an app message, committing the adds and letting alex tell
        //bob and chris about the group.
        let previousContext = SymmetricKey(size: .bits128).dataRepresentation
        let appWelcome = "Hi Bob and Chris".utf8Data

        let encryptedAppWelcome = try await alexGroup.encryptWithCommits(
            plaintext: appWelcome,
            authenticating: previousContext,
            staplingCommit: true
        )

        //MARK: Transmit messages in 1:1
        //ask the object for the in-flight prerequisites
        #expect(encryptedAppWelcome.count == 2)
        let bobQueue = try #require(
            encryptedAppWelcome.filter { $0.0 == bobKeyPackage.credential }
                .first?
                .1
        )

        //MARK: Bob group setup
        let (usedKeyPackage, welcomeOutput) = try await bob.process(
            wireWelcome: bobQueue.privateMessage,
            keyPackageId: nil,
            knownDependencies: []
        )

        //we don't allow the application to proceed unless they can
        //obtain a keypackage for everyone in that group
        let (_, alexKeyPackage) = try await alex.client.currentKeyPackage

        //here the app uses the groupArchive groupId to determine this is its
        //first view of the total group, and constructs a bundle
        let bobDiGroup = try await bob.create(
            receivedGroup: welcomeOutput,
            keyPackages: [
                alexKeyPackage.credential.referenceId: alexKeyPackage.keyPackage,
                chrisKeyPackage.credential.referenceId: chrisKeyPackage.keyPackage,
            ],
        )

        print(await bobDiGroup.totalCount)
        #expect(await bobDiGroup.totalCount == 3)

        //bob lazily constructs his send group based on what he's observed of the total group
        let bobJoinMessage = "Hello all (Alex and Chris) from Bob"
        //        let encryptedBobJoin = try await bobDiGroup.encryptWithCommits(
        //            plaintext: bobJoinMessage.utf8Data,
        //            authenticating: .init()
        //        )

    }
}

extension DiMLS.DiGroup {
    var totalCount: Int {
        totalGroup.count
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
