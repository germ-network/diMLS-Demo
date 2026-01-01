//
//  Welcome.swift
//  DiMLS
//
//  Created by Mark @ Germ on 12/16/25.
//

import Foundation

///The wire message is a Welcome, it should get transmitted with a application message to bundle send groups
///together

///Leaving application to determine wireformt for now
//extension DiMLS {
//    public struct Welcome {
//        public let bundleId: Data
//        //state not stored within the constituent groups
//        public let previouslyRemoved: [ReferenceID]
//        public let appContext: Data
//
//        public init(
//            bundleId: Data,
//            previouslyRemoved: [ReferenceID],
//            appContext: Data
//        ) {
//            self.bundleId = bundleId
//            self.previouslyRemoved = previouslyRemoved
//            self.appContext = appContext
//        }
//    }
//}
