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

// MARK: - JSON-specific strategy specializations

/// A JSON-specialized deserialization strategy.
///
/// Conformers receive a `JSONDeserializerProtocol` deserializer, which provides access
/// to JSON-specific primitives.
///
/// Types that also conform to ``CommonDeserializationStrategy`` can use their
/// `CommonDeserializer` implementation to satisfy this requirement, since
/// `JSONDeserializerProtocol` refines `CommonDeserializer`. Provide a separate
/// implementation here only when you need JSON-specific behavior.
public protocol JSONDeserializationStrategy {
    associatedtype Value: ~Copyable
    func deserialize(from deserializer: consuming some (JSONDeserializerProtocol & ~Copyable & ~Escapable)) throws(DeserializationError) -> Value
}

/// A JSON-specialized serialization strategy.
///
/// Conformers receive a `JSONSerializerProtocol` serializer, which provides access
/// to JSON-specific primitives.
///
/// Types that also conform to ``CommonSerializationStrategy`` can use their
/// `CommonSerializer` implementation to satisfy this requirement, since
/// `JSONSerializerProtocol` refines `CommonSerializer`. Provide a separate
/// implementation here only when you need JSON-specific behavior.
public protocol JSONSerializationStrategy {
    associatedtype Value: ~Copyable
    func serialize(_ value: borrowing Value, to serializer: consuming some (JSONSerializerProtocol & ~Copyable & ~Escapable)) throws(SerializationError)
}

// MARK: JSON-specialized overloads
//
// When the strategy conforms to JSONDeserializationStrategy/JSONSerializationStrategy,
// these more-specific overloads win, dispatching to the JSON-native method.
// When it doesn't, the CommonDeserializer/CommonSerializer overloads above match
// (since JSONDeserializerProtocol refines CommonDeserializer).

extension JSONDeserializerProtocol where Self: ~Copyable & ~Escapable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public consuming func deserialize<S: JSONDeserializationStrategy>(using strategy: S) throws(DeserializationError) -> S.Value {
        try strategy.deserialize(from: self)
    }

    @_alwaysEmitIntoClient
    @inline(__always)
    public consuming func deserialize<S: JSONDeserializationStrategy>(_: S.Value.Type, using strategy: S) throws(DeserializationError) -> S.Value {
        try strategy.deserialize(from: self)
    }
}

extension JSONSerializerProtocol where Self: ~Copyable & ~Escapable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public consuming func serialize<S: JSONSerializationStrategy>(_ value: borrowing S.Value, using strategy: S) throws(SerializationError) {
        try strategy.serialize(value, to: self)
    }

    @_alwaysEmitIntoClient
    @inline(__always)
    public consuming func serialize<S: JSONSerializationStrategy>(_ value: borrowing S.Value, as: S.Value.Type, using strategy: S) throws(SerializationError) {
        try strategy.serialize(value, to: self)
    }
}
