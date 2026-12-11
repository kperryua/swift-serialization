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

// A 32x32 matrix of 0/1 values, used to compare array-deserialization strategies.
private let matrixData = Data("""
[
0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
0,0,0,0,0,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,0,0,
0,0,0,0,0,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,0,0,
0,0,0,0,0,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,0,0,
0,0,0,0,0,0,0,0,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,0,0,
0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,0,0,0,
0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,1,0,0,0,
0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,0,0,0,0,
0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,0,0,0,0,0,
0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,1,0,0,0,0,0,
0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,1,0,0,0,0,0,0,
0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,1,0,0,0,0,0,0,0,
0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,1,0,0,0,0,0,0,0,0,
0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,1,0,0,0,0,0,0,0,0,0,
0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,0,0,0,0,0,0,0,0,0,0,
0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,0,0,0,0,0,0,0,0,0,0,0,
0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,0,0,0,0,0,0,0,0,0,0,0,
0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,0,0,0,0,0,0,0,0,0,0,0,0,
0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,1,0,0,0,0,0,0,0,0,0,0,0,0,
0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0,
0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
]
""".utf8)

private struct SequenceEachArray: JSONDeserializable {
    let array: [UInt8]

    static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        var res = [UInt8]()
        try deserializer.deserializeArray { seqDeserializer throws(DeserializationError) in
            try seqDeserializer.deserializeEachElement { elementDeserializer throws(DeserializationError) in
                res.append(try elementDeserializer.deserialize(UInt8.self))
            }
        }
        return .init(array: res)
    }
}

private struct SequenceEachUniqueArray: JSONDeserializable & ~Copyable {
    let array: UniqueArray<UInt8>

    static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        var res = UniqueArray<UInt8>()
        try deserializer.deserializeArray { seqDeserializer throws(DeserializationError) in
            try seqDeserializer.deserializeEachElement { elementDeserializer throws(DeserializationError) in
                res.append(try elementDeserializer.deserialize(UInt8.self))
            }
        }
        return .init(array: res)
    }
}

private struct SequenceInlineArray: JSONDeserializable & ~Copyable {
    let array: InlineArray<1024, UInt8>

    static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        let res = try deserializer.deserialize(InlineArray<1024, UInt8>.self)
        return .init(array: res)
    }
}

private struct SequenceEachInlineArray: JSONDeserializable & ~Copyable {
    let array: InlineArray<1024, UInt8>

    static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        var deserializer: Optional = deserializer // Closures can't consume a captured parameter.
        let res = try InlineArray<1024, UInt8> { span throws(DeserializationError) in
            try deserializer.take()!.deserializeArray { seqDeserializer throws(DeserializationError) in
                try seqDeserializer.deserializeEachElement { elementDeserializer throws(DeserializationError) in
                    span.append(try elementDeserializer.deserialize(UInt8.self))
                }
            }
        }
        return .init(array: res)
    }
}

func registerMatrixBenchmarks() {
    Benchmark("matrix-deserialize-codable", configuration: .standard) { benchmark in
        let deserializer = JSONDecoder()
        for _ in benchmark.scaledIterations {
            blackHole(try! deserializer.decode([UInt8].self, from: matrixData))
        }
    }
    Benchmark("matrix-deserialize-json-array", configuration: .standard) { benchmark in
        let deserializer = JSONDeserializer()
        for _ in benchmark.scaledIterations {
            blackHole(try! deserializer.deserialize([UInt8].self, from: matrixData))
        }
    }
    Benchmark("matrix-deserialize-json-sequence-each", configuration: .standard) { benchmark in
        let deserializer = JSONDeserializer()
        for _ in benchmark.scaledIterations {
            blackHole(try! deserializer.deserialize(SequenceEachArray.self, from: matrixData))
        }
    }
    Benchmark("matrix-deserialize-json-sequence-each-unique", configuration: .standard) { benchmark in
        let deserializer = JSONDeserializer()
        for _ in benchmark.scaledIterations {
            blackHoleNoncopyable(try! deserializer.deserialize(SequenceEachUniqueArray.self, from: matrixData))
        }
    }
    Benchmark("matrix-deserialize-json-sequence-inline", configuration: .standard) { benchmark in
        let deserializer = JSONDeserializer()
        for _ in benchmark.scaledIterations {
            blackHoleNoncopyable(try! deserializer.deserialize(SequenceInlineArray.self, from: matrixData))
        }
    }
    Benchmark("matrix-deserialize-json-sequence-each-inline", configuration: .standard) { benchmark in
        let deserializer = JSONDeserializer()
        for _ in benchmark.scaledIterations {
            blackHoleNoncopyable(try! deserializer.deserialize(SequenceEachInlineArray.self, from: matrixData))
        }
    }
}
