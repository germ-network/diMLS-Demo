//
//  Convenience.swift
//  SenderGroupDiMLS
//
//  Created by Mark @ Germ on 11/25/25.
//

import Foundation

typealias MLSGroupId = Data

extension String {
    public var utf8Data: Data {
        Data(utf8)
    }
}
