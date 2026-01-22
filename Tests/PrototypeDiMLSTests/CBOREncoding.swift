//
//  CBOREncoding.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 1/4/26.
//

import Crypto
import DistributedMLS
import Foundation
import Testing

@testable import PrototypeDiMLS

struct Test {
    @Test func testCombinedHPKE() throws {
        let combined = CombinedHPKE(
            cipherText: .mock(),
            encapsulatedKey: .mock()
        )

        let encoded = combined.encode(options: .init())

        let decoded = try CombinedHPKE(cbor: .init(encoded))
        #expect(decoded.cipherText == combined.cipherText)
        #expect(decoded.encapsulatedKey == combined.encapsulatedKey)
    }

    @Test func testDiPrototypeCommit() throws {
        let commit = DiPrototypeCommit.WireFormat(
            mlsCommit: .mock(),
            coveredProposals: [.mock()],
            remoteProposal: .mock(),
        )

        //test as the parent enum
        let controlMessage = ControlMessageState.WireFormat.commit(commit)
        let encodedEnum = controlMessage.encode(options: .init())
        let decodedEnum = try ControlMessageState.WireFormat(cbor: .init(encodedEnum))

        guard case .commit(let wireFormat) = decodedEnum else {
            #expect(Bool(false))
            return
        }
        #expect(wireFormat.mlsCommit == commit.mlsCommit)
        #expect(wireFormat.coveredProposals == commit.coveredProposals)
        #expect(wireFormat.remoteProposal == commit.remoteProposal)

    }

    @Test(
        "Test DiPrototypeWelcome encode",
        arguments: [nil, DiMLS.Dependency.mock()]
    )
    func testDiPrototypeWelcome(
        _ dependency: DiMLS.Dependency?
    ) throws {
        let welcome = DiPrototypeWelcome.WireFormat.mock(dependency: dependency)

        //test as the parent enum
        let controlMessage = ControlMessageState.WireFormat.welcome(welcome)
        let encodedEnum = controlMessage.encode(options: .init())
        let decodedEnum = try ControlMessageState.WireFormat(cbor: .init(encodedEnum))

        guard case .welcome(let wireFormat) = decodedEnum else {
            #expect(Bool(false))
            return
        }
        #expect(wireFormat.diGroupId == welcome.diGroupId)
        #expect(wireFormat.mlsWelcome == welcome.mlsWelcome)
        #expect(wireFormat.signature == welcome.signature)

        if let dependency {
            let decoded = try #require(wireFormat.dependency)
            #expect(decoded.epoch == dependency.epoch)
            #expect(decoded.pskSource == dependency.pskSource)
        }
    }

    @Test func testStapledMessage() throws {
        let stapledMessage = StapledMessage(
            appMessage: .mock(),
            control: .welcome(.mock(dependency: nil))
        )
        let encoded = stapledMessage.encode(options: .init())
        let decoded = try StapledMessage(cbor: .init(encoded))

        #expect(decoded.appMessage == stapledMessage.appMessage)
        guard case .welcome = decoded.control else {
            #expect(Bool(false))
            return
        }
    }
}

extension DiMLS.Dependency {
    static func mock() -> Self {
        .init(pskSource: .mock(), epoch: .random(in: .min...UInt64.max))
    }
}

extension DiPrototypeWelcome.WireFormat {
    static func mock(dependency: DiMLS.Dependency?) -> DiPrototypeWelcome.WireFormat {
        .init(
            diGroupId: .mock(),
            joinedMembers: .mock(),
            mlsWelcome: .mock(),
            dependency: dependency,
            signature: .mock()
        )
    }
}

extension Data {
    static func mock() -> Data {
        SymmetricKey(size: .bits256).dataRepresentation
    }
}

extension [DiMLS.ReferenceID: UInt64] {
    static func mock() -> Self {
        [
            .mock(): .random(in: .min...UInt64.max),
            .mock(): .random(in: .min...UInt64.max),
        ]
    }
}
