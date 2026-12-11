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

import Benchmark
import Foundation
import Serialization
import SerializationJSON

// Benchmarks for the `JSONPrimitive` paths: parsing into a primitive tree, serializing one, comparing two,
// and decoding a typed value out of one with `JSONPrimitiveDeserializer`.

private func registerPrimitive<T: JSONDeserializable>(_ name: String, _ type: T.Type, data: Data) {
    Benchmark("\(name)-primitive-parse", configuration: .standard) { benchmark in
        let deserializer = JSONDeserializer()
        for _ in benchmark.scaledIterations {
            blackHole(try! deserializer.deserialize(JSONPrimitive.self, from: data))
        }
    }
    let tree = try! JSONDeserializer().deserialize(JSONPrimitive.self, from: data)
    Benchmark("\(name)-primitive-serialize", configuration: .standard) { benchmark in
        let serializer = JSONSerializer()
        for _ in benchmark.scaledIterations {
            blackHole(try! serializer.serialize(tree).count)
        }
    }
    let other = try! JSONDeserializer().deserialize(JSONPrimitive.self, from: data)
    Benchmark("\(name)-primitive-equal", configuration: .standard) { benchmark in
        for _ in benchmark.scaledIterations {
            blackHole(tree == other)
        }
    }
    Benchmark("\(name)-primitive-decode", configuration: .standard) { benchmark in
        let deserializer = JSONDeserializer()
        for _ in benchmark.scaledIterations {
            let primitive = try! deserializer.deserialize(JSONPrimitive.self, from: data)
            blackHole(try! T.deserialize(from: JSONPrimitiveDeserializer(value: primitive)))
        }
    }
}

func registerPrimitiveBenchmarks() {
    registerPrimitive("twitter", Twitter.self, data: twitterData)
    registerPrimitive("canada", CoordinateFormat.self, data: canadaData)
    registerPrimitive("catalog", Catalog.self, data: catalogData)
}
