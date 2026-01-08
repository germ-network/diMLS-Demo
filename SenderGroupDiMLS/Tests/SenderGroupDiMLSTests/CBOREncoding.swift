//
//  CBOREncoding.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 1/4/26.
//

import Crypto
import DiMLS
import Foundation
import Testing

@testable import SenderGroupDiMLS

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
            proposal: .mock()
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
        #expect(wireFormat.proposal == commit.proposal)

    }

    @Test func testDiPrototypeWelcome() throws {
        let welcome = DiPrototypeWelcome.WireFormat.mock()

        //test as the parent enum
        let controlMessage = ControlMessageState.WireFormat.welcome(welcome)
        let encodedEnum = controlMessage.encode(options: .init())
        let decodedEnum = try ControlMessageState.WireFormat(cbor: .init(encodedEnum))

        guard case .welcome(let wireFormat) = decodedEnum else {
            #expect(Bool(false))
            return
        }
        #expect(wireFormat.diGroupId == welcome.diGroupId)
        #expect(wireFormat.removed == welcome.removed)
        #expect(wireFormat.mlsWelcome == welcome.mlsWelcome)
        #expect(wireFormat.signature == welcome.signature)
    }

    @Test func testStapledMessage() throws {
        let stapledMessage = StapledMessage(
            appMessage: .mock(),
            control: .welcome(.mock())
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

extension DiPrototypeWelcome.WireFormat {
    static func mock() -> DiPrototypeWelcome.WireFormat {
        .init(
            diGroupId: .mock(),
            joinedMembers: .mock(),
            removed: [.mock()],
            mlsWelcome: .mock(),
            signature: .mock()
        )
    }
}

extension DiGroupContext.Removed {
    static func mock() -> DiGroupContext.Removed {
        .init(
            referenceId: .mock(),
            epoch: .random(in: 0..<UInt64.max)
        )
    }
}

extension Data {
    static func mock() -> Data {
        SymmetricKey(size: .bits256).dataRepresentation
    }
}

extension [DiMLS.ReferenceID : Bool] {
    static func mock() -> Self {
        [
            .mock(): true,
            .mock(): false
        ]
    }
}
