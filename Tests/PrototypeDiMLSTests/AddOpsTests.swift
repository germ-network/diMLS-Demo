//
//  AddOpsTests.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 1/1/26.
//

import DistributedMLS
import PrototypeDiMLS
import Testing

struct AddOpsTests {
    let alex: TestClient<DiMLSPrototype<TieredCredential, MlsRsSendGroup>>
    let bundle: TestBundle<DiMLSPrototype<TieredCredential, MlsRsSendGroup>>

    init() async throws {
        (bundle, alex) =
            try await TestBundle
            .create(mockCredentialFactory: TieredCredential.mock)
    }

    //getting follow welcome before the initial welcome
    @Test func testFollowWelcome() async throws {
        let bob = try await bundle.addMember()
        let chris = try await bundle.addMember()
        //        let dawn = try await bundle.addMember()
    }

    //Alice forms group with Bob and Chris.
    //Alex and Bob both add Dawn via a different credential,
    //Chris shadows Alex's add
    //should all work out in the end
    @Test func testSimultaneousWelcome() async throws {
        let bob = try await bundle.addMember()

    }

}

extension DiMLSPrototype {
    //round-trip with tree members for a base setup with all send groups
    //created and
    func setup(
        second: DiMLSPrototype<C, M>,
        third: DiMLSPrototype<C, M>
    ) async throws {
        //        let (_, secondKeyPackage) = try await second.currentKeyPackage
        //        let (_, thirdKeyPackage) = try await third.currentKeyPackage
        //
        //        let firstGroup = try createGroup(diGroupId: nil)
        //        try await firstGroup.stageAdd(member: secondKeyPackage)
        //        try await firstGroup.stageAdd(member: thirdKeyPackage)
        //
        //        let appWelcome = "Second, meet Third".utf8Data
        //        let encryptedAppWelcome = try await firstGroup.encryptWithCommits(
        //            plaintext: appWelcome,
        //            authenticating: .init()
        //        )
        //        #expect(encryptedAppWelcome.recipients.count == 2)
        //
        //        //MARK: Setup second
        //        let secondWelcome = try #require(
        //            encryptedAppWelcome.recipients[secondKeyPackage.credential]?
        //                .first?
        //                .asWelcome
        //        )
        //        let (_, secondWelcomeOutput) = try await second.process(
        //            mlsWelcome: secondWelcome.mlsWelcome,
        //            keyPackageId: nil
        //        )
        //
        //        //we don't allow the application to proceed unless they can
        //        //obtain a keypackage for everyone in that group
        //        let (_, firstKeyPackage) = try currentKeyPackage
        //
        //        let secondDiGroup = try await env.bob.create(
        //            receivedGroup: welcomeOutput,
        //            keyPackages: [
        //                alexKeyPackage.credential.referenceId: alexKeyPackage.keyPackage,
        //                chrisKeyPackage.credential.referenceId: chrisKeyPackage.keyPackage,
        //            ],
        //            diMlsWelcome: bobWelcome
        //        )
        //
        //        //MARK: Setup third
        //        let thirdWelcome = try #require(
        //            encryptedAppWelcome.recipients[thirdKeyPackage.credential]?
        //                .first?
        //                .asWelcome
        //        )
        //        let (_, thirdWelcomeOutput) = try await third.process(
        //            mlsWelcome: thirdWelcome.mlsWelcome,
        //            keyPackageId: nil
        //        )
        //
        //        return firstGroup
    }
}
