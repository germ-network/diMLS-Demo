//
//  AddOpsTests.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 1/1/26.
//

import DiMLS
import SenderGroupDiMLS
import Testing

struct AddOpsTests {

    //Alice forms group with Bob and Chris.
    //Alex and Bob both add Dawn via a different credential,
    //Chris shadows Alex's add
    //should all work out in the end
    @Test func testSimultaneousWelcome() async throws {
        let env = try TestFour(
            type: DiMLSPrototype<TieredCredential, MlsRsSendGroup>.self,
            mockCredentialFactory: TieredCredential.mock
        )
    }

}

struct TestFour<C: DiMLS.Client> {
    let alex: C
    let bob: C
    let chris: C
    let dawn: C

    init(
        type: C.Type,
        mockCredentialFactory: (() -> C.Credential)
    ) throws {
        alex = try C.create(credential: mockCredentialFactory())
        bob = try C.create(credential: mockCredentialFactory())
        chris = try C.create(credential: mockCredentialFactory())
        dawn = try C.create(credential: mockCredentialFactory())
    }
}

extension DiMLSPrototype {
    //round-trip with tree members for a base setup with all send groups
    //created and
    func setup(
        second: DiMLSPrototype<C, M>,
        third: DiMLSPrototype<C, M>
    ) throws -> (Group) {
        let firstGroup = try createGroup(diGroupId: nil)

        return firstGroup
    }
}
