//
//  TestBundle.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 1/2/26.
//

import DiMLS
import Foundation
import SenderGroupDiMLS
import Testing

final class TestBundle<C: DiMLS.Client> {
    var members: [TestClient<C>]

    //cache
    private var keyPackages: [DiMLS.ReferenceID: DiMLS.CredentialedKeyPackage<C.Credential>] = [:]

    private let mockCredentialFactory: (() -> C.Credential)

    static func create(
        mockCredentialFactory: @escaping (() -> C.Credential)
    ) async throws -> (TestBundle, TestClient<C>) {
        let bundle = try await TestBundle(mockCredentialFactory: mockCredentialFactory)

        return (
            bundle,
            try bundle.members.first.tryUnwrap
        )
    }

    private init(mockCredentialFactory: @escaping (() -> C.Credential)) async throws {
        self.mockCredentialFactory = mockCredentialFactory
        let firstMember = try C.create(credential: mockCredentialFactory())
        let group = try await firstMember.createGroup(diGroupId: nil)

        let (_, keyPackage) = try await firstMember.currentKeyPackage
        keyPackages[keyPackage.credential.referenceId] = keyPackage

        members = [
            .init(
                client: firstMember,
                group: group
            )
        ]
    }

    //for bootstrap purposes, first member adds and ensures
    //new send group is setup and received by everyone
    func addMember(credential: C.Credential? = nil) async throws -> TestClient<C> {
        let newCredential = credential ?? mockCredentialFactory()
        let newClient = try C.create(credential: newCredential)

        let (newKpkgId, newKeyPackage) = try await newClient.currentKeyPackage

        //add the new member
        let first = try members.first.tryUnwrap.group
        try await first.stageAdd(member: newKeyPackage)

        let encryptOutputs = try await first.encryptWithCommits(
            plaintext: "introducing new member".utf8Data,
            authenticating: .init(),
            staplingCommit: true
        )

        assert(encryptOutputs.count == 1)
        let (credential, encryptOutput) = try #require(encryptOutputs.first)
        assert(credential == newCredential)

        //new member starts receiving
        let (_, welcomeOutput) = try await newClient.process(
            wireWelcome: encryptOutput.privateMessage,
            keyPackageId: newKpkgId
        )

        let newDiGroup = try await newClient.create(
            receivedGroup: welcomeOutput,
            keyPackages: keyPackages.mapValues(\.keyPackage),
        )

        //new member joins
        let join = try await newDiGroup.encryptWithCommits(
            plaintext: "hi everyone".utf8Data,
            authenticating: .init(),
            staplingCommit: true
        )

        //for each, process add, then join
        for member in members {
            //            let (_, addResult) = try await member.group
        }

        let newMember = TestClient(client: newClient, group: newDiGroup)
        members.append(newMember)

        return newMember
    }
}

struct TestClient<C: DiMLS.Client> {
    let client: C
    let group: C.Group
}

extension Optional {
    var tryUnwrap: Wrapped {
        get throws {
            guard let self else {
                throw SenderGroupError.generic("unwrap")
            }
            return self
        }
    }
}
