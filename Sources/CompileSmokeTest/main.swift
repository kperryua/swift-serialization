//===----------------------------------------------------------------------===//
//
// This source file is part of the Swift.org open source project
//
// Copyright (c) 2026 Apple Inc. and the Swift project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See https://swift.org/LICENSE.txt for license information
// See https://swift.org/CONTRIBUTORS.txt for the list of Swift project authors
//
//===----------------------------------------------------------------------===//

import Serialization
import SerializationJSON

@JSONSerializable
@JSONDeserializable
struct Measurement {
    let name: String
    let count: Int
    let value: Double
    let ratio: Float
}

func runLinkTest() -> Bool {
    var json = #"{"name":"a","count":3,"value":1.5,"ratio":0.25}"#
    return json.withUTF8 { buffer in
        do throws(DeserializationError) {
            let decoded = try JSONDeserializer().deserialize(Measurement.self, from: buffer.span.bytes)
            return decoded.count == 3 && decoded.value == 1.5 && decoded.ratio == 0.25
        } catch {
            return false
        }
    }
}

if !runLinkTest() {
    fatalError("Embedded link test failed")
}
