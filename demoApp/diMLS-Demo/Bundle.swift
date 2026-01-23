//
//  Item.swift
//  diMLS-Demo
//
//  Created by Mark @ Germ on 12/14/25.
//

import CryptoKit
import Foundation
import PrototypeDiMLS
import SwiftUI

@Observable
final class Bundle {
    var items = [Item]()
    
    final class Item: Identifiable {
        let client: DiMLSPrototype<TieredCredential, MlsRsSendGroup>
        let group: DiMLSPrototype<TieredCredential, MlsRsSendGroup>.Group
        
        init(
            client: DiMLSPrototype<TieredCredential, MlsRsSendGroup>,
            group: DiMLSPrototype<TieredCredential, MlsRsSendGroup>.Group
        ) {
            self.client = client
            self.group = group
        }
    }
}


extension TieredCredential {
    static func mock() -> Self {
        .init(
            referenceId: SymmetricKey(size: .bits128).dataRepresentation,
            mutableId: SymmetricKey(size: .bits128).dataRepresentation
        )
    }
}

extension ContiguousBytes {
    var dataRepresentation: Data {
        withUnsafeBytes {
            Data(Array($0))
        }
    }
}
