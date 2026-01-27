//
//  WireDependency.swift
//  PrototypeDiMLS
//
//  Created by Mark @ Germ on 1/27/26.
//

import DistributedMLS
import Foundation

struct WireWelcome {
    let dependency: [DiMLS.Dependency]
    let coDependency: Data?
}
