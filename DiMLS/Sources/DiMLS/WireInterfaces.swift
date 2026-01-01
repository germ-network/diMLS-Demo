//
//  WireInterfaces.swift
//  DiMLS
//
//  Created by Mark @ Germ on 12/31/25.
//

import Foundation

///Interfaces for DiGroup wireformats

//using codable for prototyping but
public protocol DiControlMessage: Sendable, Codable {
    associatedtype Welcome: DiWelcome
    associatedtype Commit: DiCommit

    var asCommit: Commit? { get }
    var asWelcome: Welcome? { get }
}

public protocol DiWelcome {

}

public protocol DiCommit {

}
