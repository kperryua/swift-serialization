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

// Structs borrowed from SerializationTests

/// A JSON-specific deserialization strategy that extracts the JSONPrimtivie.Number
/// of a JSON number using `deserializeNumber()` on `JSONDeserializerProtocol`.
struct JSONNumberDeserializationStrategy: JSONDeserializationStrategy {
    typealias Value = JSONPrimitive.Number

    func deserialize(from deserializer: consuming some (JSONDeserializerProtocol & ~Copyable & ~Escapable)) throws(DeserializationError) -> JSONPrimitive.Number {
        return try deserializer.deserializeNumber()
    }
}

@JSONDeserializable
struct DeserializableByJSONNumberAsString {
    @DeserializeBy(JSONNumberDeserializationStrategy())
    let price: JSONPrimitive.Number
    let name: String
}

@JSONSerializable
@JSONDeserializable
struct SerializableByDictionaryWithLosslessKey {
    @SerializeBy([.losslessStringConversion : .pass])
    let scores: [Int:String]
}

@JSONSerializable
@JSONDeserializable
enum SimpleStatus: Equatable {
    case active
    case inactive
}

@JSONSerializable
@JSONDeserializable
enum TaskStatus: Equatable {
    @SerializedName("in_progress") case inProgress
    case done
}

@JSONSerializable
@JSONDeserializable
enum FlexibleStatus: Equatable {
    @DeserializationAlias("in-progress") @SerializedName("in_progress") case inProgress
    case done
}

@JSONSerializable
@JSONDeserializable
enum Shape: Equatable {
    case circle(radius: Double)
    case point
}

@JSONSerializable
@JSONDeserializable
enum RawStatus: String, Equatable {
    case began
    case ended = "END"
}

@CommonSerializable
@CommonDeserializable
enum CommonRawStatus: Int, Equatable {
    case low = 1
    case high = 10
}

@JSONSerializable
@JSONDeserializable
enum Wrapper: Equatable {
    case single(Int)
    case pair(String, Int)
}
