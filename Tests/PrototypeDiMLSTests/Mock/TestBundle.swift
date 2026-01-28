//
//  TestBundle.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 1/2/26.
//

import DistributedMLS
import Foundation
import PrototypeDiMLS
import Testing

public final class TestBundle<Client: DiMLS.Client> {
    var members: [DiMLS.ReferenceID: TestClient<Client>]

    //cache
    private var keyPackages: [DiMLS.ReferenceID: DiMLS.CredentialedKeyPackage<Client.Credential>] =
        [:]

    private let mockCredentialFactory: (() -> Client.Credential)

    static public func create(
        mockCredentialFactory: @escaping (() -> Client.Credential)
    ) async throws -> (TestBundle, TestClient<Client>) {
        let bundle = try TestBundle(mockCredentialFactory: mockCredentialFactory)

        return (
            bundle,
            try bundle.members.values.first.tryUnwrap
        )
    }

    private init(mockCredentialFactory: @escaping (() -> Client.Credential)) throws {
        self.mockCredentialFactory = mockCredentialFactory
        let credential = mockCredentialFactory()
        let firstMember = try Client.create(credential: credential)
        let group = try firstMember.createGroup(diGroupId: nil)

        let (_, keyPackage) = try firstMember.currentKeyPackage
        keyPackages[keyPackage.credential.referenceId] = keyPackage
        let member = TestClient(client: firstMember, group: group)

        members = [credential.referenceId: member]
    }

    //for bootstrap purposes, first member adds and ensures
    //new send group is setup and received by everyone
    public func addMember(
        credential: Client.Credential? = nil
    ) async throws -> TestClient<Client> {
        print("started add")
        let newCredential = credential ?? mockCredentialFactory()
        let newClient = try Client.create(credential: newCredential)

        let (newKpkgId, newKeyPackage) = try newClient.currentKeyPackage

        //add the new member
        let firstClient = try members.values.first.tryUnwrap
        let firstClientCredential = firstClient.client.credential
        try firstClient.group.stageAdd(member: newKeyPackage)

        let welcomeAppmessage = "introducing new member".utf8Data
        let encryptOutputs = try firstClient.group.encryptWithCommits(
            plaintext: welcomeAppmessage,
            authenticating: .init(),
            staplingCommit: true
        )

        let newMemberChannel = try encryptOutputs[newCredential].tryUnwrap

        //new member starts receiving
        let (_, welcomeOutput) = try newClient.process(
            wireWelcome: newMemberChannel.privateMessage,
            keyPackageId: newKpkgId,
            knownDependencies: []
        )

        //this was the initial add, so expect it to generate a dependency
        let dependency = try #require(welcomeOutput.keyedDependency)

        //as the first non-dependent add for this diGroup, the client creates
        //a new diGroup to handle this.
        let newDiGroup = try newClient.create(
            receivedGroup: welcomeOutput,
            keyPackages: keyPackages.mapValues(\.keyPackage),
        )

        //check the appMessage
        let appCiphertext = try #require(welcomeOutput.appPrivateMessage)
        let result = try newDiGroup.received(
            privateMessage: appCiphertext,
            sender: welcomeOutput.senderReferenceId
        )
        #expect(result.application == welcomeAppmessage)
        #expect(result.authenticating.isEmpty)

        //new member joins
        //decoupled send group creation from encryption path
        assert(newDiGroup.needsSendChannelSetup)

        let snapshot = try newDiGroup.prepareSendChannelSetup()

        try newDiGroup
            .setupChannel(
                input: .init(
                    snapshotId: snapshot.id,
                    diGroupID: snapshot.diGroupID,
                    myCredential: newClient.credential,
                    remotes: snapshot.remotes.reduce(into: [:]) {
                        result,
                        remote in
                        result[remote.key] = .init(
                            keyPackage: try members[remote.key]
                                .tryUnwrap
                                .client.currentKeyPackage.keyPackage,
                            theirEpoch: remote.value.epoch
                        )
                    },
                    dependency: snapshot.dependency
                )
            )

        var joined: [Client.Credential: Data] = [:]
        for client in members.values {
            joined[client.client.credential] = try client.client.currentKeyPackage.keyPackage
                .keyPackage
        }

        let joinAppMessage = "hi everyone".utf8Data
        let joinOutput = try newDiGroup.encryptWithCommits(
            plaintext: joinAppMessage,
            authenticating: .init(),
            staplingCommit: true
        )
        #expect(joinOutput.count == members.count)

        //now we have a commit and a welcome for everyone else to process
        for (credential, channel) in joinOutput {
            let member = try members[credential.referenceId].tryUnwrap

            if credential != firstClientCredential {
                //needs to process the add from first

                #expect(throws: (any Error).self) {
                    try member.received(
                        wireWelcome: channel.privateMessage,
                        knownDependencies: [dependency],
                        expecting: .init(
                            application: joinAppMessage,
                            authenticating: .init(),
                            sender: newCredential.encoded
                        )
                    )
                }

                let welcomeChannel = try encryptOutputs[credential].tryUnwrap

                print("process TestBundle commit")
                let result = try member.group.received(
                    ciphertext: welcomeChannel.privateMessage,
                    senderHint: firstClientCredential.referenceId
                )
            }

            try member.received(
                wireWelcome: channel.privateMessage,
                knownDependencies: [dependency],
                expecting: .init(
                    application: joinAppMessage,
                    authenticating: .init(),
                    sender: newCredential.encoded
                )
            )

        }

        let newMember = TestClient(client: newClient, group: newDiGroup)
        members[newCredential.referenceId] = (newMember)

        print("finished add")
        return newMember
    }

    func messageAll() {
        //collect the messages

    }
}

public struct TestClient<C: DiMLS.Client> {
    public let client: C
    public let group: C.Group

    //process a incoming welcome

    func received(
        wireWelcome: Data,
        knownDependencies: [DiMLS.KeyedDependency],
        expecting: DiMLS.AppPlaintext?
    ) throws {
        let (keyPackageId, welcomeOutput) = try client.process(
            wireWelcome: wireWelcome,
            keyPackageId: nil,
            knownDependencies: knownDependencies
        )

        let result = try group.received(
            welcome: welcomeOutput,
            myCredential: client.credential)
        #expect(result == expecting)
    }
}

extension Optional {
    var tryUnwrap: Wrapped {
        get throws {
            guard let self else {
                throw PrototypeDiGroupError.generic("unwrap")
            }
            return self
        }
    }
}
