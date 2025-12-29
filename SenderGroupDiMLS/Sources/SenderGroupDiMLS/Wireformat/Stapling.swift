//
//  Stapling.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 12/29/25.
//

import Foundation

///without leafnode copying we have to staple together messages to mock the behavior

//welcome attaches a keyPackage for the corresponding sender leafNode
struct StapledWelcome: Codable {
    let welcome: Data
    let keyPackage: Data
}
