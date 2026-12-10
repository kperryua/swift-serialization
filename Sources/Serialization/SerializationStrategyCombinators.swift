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

// Each combinator is generic over its component strategies without constraining them.
// It conforms to each direction conditionally, when
// its components conform in that direction. A combinator whose components only
// serialize can therefore still be used for serialization, and the leading-dot helpers
// below are declared once per direction so overload resolution never sees two
// candidates for the same call.

// MARK: - PassthroughStrategy

/// A strategy that delegates to the value's own `CommonSerializable` and
/// `CommonDeserializable` conformances.
///
///     @SerializeBy([.losslessStringConversion : .pass])
///     let scores: [(Int, MyStruct)]
///
public struct PassthroughSerializationStrategy<Value: ~Copyable> {
    public init() {}
}

extension PassthroughSerializationStrategy: CommonSerializationStrategy where Value: CommonSerializable & ~Copyable {
    public func serialize(_ value: borrowing Value, to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(value)
    }
}

extension PassthroughSerializationStrategy: CommonDeserializationStrategy where Value: CommonDeserializable & ~Copyable {
    public func deserialize(from deserializer: consuming some (CommonDeserializer & ~Copyable & ~Escapable)) throws(DeserializationError) -> Value {
        try deserializer.deserialize(Value.self)
    }
}

// MARK: - ArrayElementStrategy

/// A strategy that serializes/deserializes an `Array` by applying an inner strategy
/// to each element.
///
///     @SerializeBy(.array(.base64))
///     let attachments: [Data]
///
public struct ArrayElementSerializationStrategy<Element> {
    private let elementStrategy: Element

    public init(_ elementStrategy: Element) {
        self.elementStrategy = elementStrategy
    }
}

extension ArrayElementSerializationStrategy: CommonSerializationStrategy where Element: CommonSerializationStrategy, Element.Value: Copyable {
    public func serialize(_ value: borrowing [Element.Value], to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        let strategy = elementStrategy
        var arraySerializer = try serializer.beginArray(elementCount: value.count)
        for index in value.indices {
            try arraySerializer.elementSerializer().serialize(value[index], using: strategy)
        }
        try arraySerializer.finish()
    }
}

extension ArrayElementSerializationStrategy: CommonDeserializationStrategy where Element: CommonDeserializationStrategy, Element.Value: Copyable {
    public func deserialize(from deserializer: consuming some (CommonDeserializer & ~Copyable & ~Escapable)) throws(DeserializationError) -> [Element.Value] {
        var arrayDeserializer = try deserializer.beginArray()
        var result = [Element.Value]()
        if let hint = arrayDeserializer.capacityHint {
            result.reserveCapacity(hint)
        }
        while let elementDeserializer = try arrayDeserializer.nextElement() {
            result.append(try elementDeserializer.deserialize(using: elementStrategy))
        }
        try arrayDeserializer.finish()
        return result
    }
}

// MARK: - DictionaryPairsSerializationStrategy

/// A strategy that serializes a sequence of key-value pairs as a dictionary/map,
/// applying separate strategies to keys and values.
///
///     @SerializeBy([.losslessStringConversion : .pass])
///     let scores: [(Int, String)]
///     // Serializes as: {"1": "Alice", "2": "Bob"}
public struct DictionaryPairsSerializationStrategy<KeyStrategy, ValueStrategy> {
    private let keyStrategy: KeyStrategy
    private let valueStrategy: ValueStrategy

    public init(key: KeyStrategy, value: ValueStrategy) {
        self.keyStrategy = key
        self.valueStrategy = value
    }
}

extension DictionaryPairsSerializationStrategy: CommonSerializationStrategy where KeyStrategy: CommonSerializationStrategy, ValueStrategy: CommonSerializationStrategy, KeyStrategy.Value: Hashable & Copyable, ValueStrategy.Value: Copyable {
    public func serialize(_ value: borrowing [(KeyStrategy.Value, ValueStrategy.Value)], to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        let kStrategy = keyStrategy
        let vStrategy = valueStrategy
        var dictSerializer = try serializer.beginDictionary(pairCount: value.count)
        for index in value.indices {
            let (k, v) = value[index]
            try dictSerializer.keySerializer().serialize(k, using: kStrategy)
            try dictSerializer.valueSerializer().serialize(v, using: vStrategy)
        }
        try dictSerializer.finish()
    }
}

extension DictionaryPairsSerializationStrategy: CommonDeserializationStrategy where KeyStrategy: CommonDeserializationStrategy, ValueStrategy: CommonDeserializationStrategy, KeyStrategy.Value: Hashable & Copyable, ValueStrategy.Value: Copyable {
    public func deserialize(from deserializer: consuming some (CommonDeserializer & ~Copyable & ~Escapable)) throws(DeserializationError) -> [(KeyStrategy.Value, ValueStrategy.Value)] {
        var dictDeserializer = try deserializer.beginDictionary()
        var result = [(KeyStrategy.Value, ValueStrategy.Value)]()
        if let hint = dictDeserializer.capacityHint {
            result.reserveCapacity(hint)
        }
        while let keyDeserializer = try dictDeserializer.nextKeyDeserializer() {
            let key = try keyDeserializer.deserialize(using: keyStrategy)
            let value = try dictDeserializer.nextValue().deserialize(using: valueStrategy)
            result.append((key, value))
        }
        try dictDeserializer.finish()
        return result
    }
}

// MARK: - DictionarySerializationStrategy

/// A strategy that serializes/deserializes a Swift `Dictionary` by applying separate
/// strategies to each key and value.
///
/// Unlike `DictionaryPairsSerializationStrategy` (which operates on `[(K, V)]` tuples),
/// this strategy works directly with `Dictionary<K, V>`:
///
///     @SerializeBy([.losslessStringConversion : .pass])
///     let scores: [Int: String]
///     // Serializes as: {"1": "Alice", "2": "Bob"}
///
///     @SerializeBy([.losslessStringConversion : .array(.dateFormat(.iso8601))])
///     let schedule: [UInt8: [Date]]
///     // Serializes as: {"1": ["2026-02-14T10:00:00Z"], "42": ["2026-11-11T11:11:00Z"]}
public struct DictionarySerializationStrategy<KeyStrategy, ValueStrategy> {
    private let keyStrategy: KeyStrategy
    private let valueStrategy: ValueStrategy

    public init(key: KeyStrategy, value: ValueStrategy) {
        self.keyStrategy = key
        self.valueStrategy = value
    }
}

extension DictionarySerializationStrategy: CommonSerializationStrategy where KeyStrategy: CommonSerializationStrategy, ValueStrategy: CommonSerializationStrategy, KeyStrategy.Value: Hashable & Copyable, ValueStrategy.Value: Copyable {
    public func serialize(_ value: borrowing [KeyStrategy.Value: ValueStrategy.Value], to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        let kStrategy = keyStrategy
        let vStrategy = valueStrategy
        var dictSerializer = try serializer.beginDictionary(pairCount: value.count)
        for index in value.indices {
            let k = value.keys[index]
            let v = value.values[index]
            try dictSerializer.keySerializer().serialize(k, using: kStrategy)
            try dictSerializer.valueSerializer().serialize(v, using: vStrategy)
        }
        try dictSerializer.finish()
    }
}

extension DictionarySerializationStrategy: CommonDeserializationStrategy where KeyStrategy: CommonDeserializationStrategy, ValueStrategy: CommonDeserializationStrategy, KeyStrategy.Value: Hashable & Copyable, ValueStrategy.Value: Copyable {
    public func deserialize(from deserializer: consuming some (CommonDeserializer & ~Copyable & ~Escapable)) throws(DeserializationError) -> [KeyStrategy.Value: ValueStrategy.Value] {
        var dictDeserializer = try deserializer.beginDictionary()
        var result = [KeyStrategy.Value: ValueStrategy.Value]()
        if let hint = dictDeserializer.capacityHint {
            result.reserveCapacity(hint)
        }
        while let keyDeserializer = try dictDeserializer.nextKeyDeserializer() {
            let key = try keyDeserializer.deserialize(using: keyStrategy)
            result[key] = try dictDeserializer.nextValue().deserialize(using: valueStrategy)
        }
        try dictDeserializer.finish()
        return result
    }
}

// MARK: - LosslessStringSerializationStrategy

/// A strategy that serializes/deserializes a value as a string using its
/// `LosslessStringConvertible` conformance. It serializes via
/// `description` and deserializes via `init?(_ description:)`:
///
///     @SerializeBy(.losslessStringConversion)
///     let port: UInt16
///     // Serializes as: "8080"
///
public struct LosslessStringSerializationStrategy<Value: LosslessStringConvertible>: CommonSerializationStrategy, CommonDeserializationStrategy {
    public init() {}

    public func serialize(_ value: borrowing Value, to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(value.description)
    }

    public func deserialize(from deserializer: consuming some (CommonDeserializer & ~Copyable & ~Escapable)) throws(DeserializationError) -> Value {
        let string = try deserializer.deserialize(String.self)
        guard let value = Value(string) else {
            throw .dataCorrupted(message: "Failed to convert '\(string)' to \(Value.self) via LosslessStringConvertible")
        }
        return value
    }
}

// MARK: - Convenience static members
//
// One family per protocol, each mentioning only its own direction.

extension CommonSerializationStrategy {
    /// Apply an inner strategy element-wise to an array.
    public static func array<S: CommonSerializationStrategy>(_ elementStrategy: S) -> ArrayElementSerializationStrategy<S> where Self == ArrayElementSerializationStrategy<S>, S.Value: Copyable {
        .init(elementStrategy)
    }

    /// Apply separate strategies to the keys and values of a sequence of pairs, as a dictionary.
    public static func dictionary<K: CommonSerializationStrategy, V: CommonSerializationStrategy>(key: K, value: V) -> DictionaryPairsSerializationStrategy<K, V> where Self == DictionaryPairsSerializationStrategy<K, V>, K.Value: Hashable & Copyable, V.Value: Copyable {
        .init(key: key, value: value)
    }

    /// Apply separate strategies to the keys and values of a `Dictionary`.
    public static func dictionary<K: CommonSerializationStrategy, V: CommonSerializationStrategy>(key: K, value: V) -> DictionarySerializationStrategy<K, V> where Self == DictionarySerializationStrategy<K, V>, K.Value: Hashable & Copyable, V.Value: Copyable {
        .init(key: key, value: value)
    }

    /// Use the value's own `CommonSerializable` conformance (the identity/passthrough strategy).
    public static func passthrough<T: CommonSerializable & ~Copyable>() -> PassthroughSerializationStrategy<T> where Self == PassthroughSerializationStrategy<T> {
        .init()
    }

    /// Use the value's `LosslessStringConvertible` conformance, represented as a string.
    public static func losslessStringConversion<T: LosslessStringConvertible>() -> LosslessStringSerializationStrategy<T> where Self == LosslessStringSerializationStrategy<T> {
        .init()
    }
}

extension CommonDeserializationStrategy {
    /// Apply an inner strategy element-wise to an array.
    public static func array<S: CommonDeserializationStrategy>(_ elementStrategy: S) -> ArrayElementSerializationStrategy<S> where Self == ArrayElementSerializationStrategy<S>, S.Value: Copyable {
        .init(elementStrategy)
    }

    /// Apply separate strategies to the keys and values of a sequence of pairs, as a dictionary.
    public static func dictionary<K: CommonDeserializationStrategy, V: CommonDeserializationStrategy>(key: K, value: V) -> DictionaryPairsSerializationStrategy<K, V> where Self == DictionaryPairsSerializationStrategy<K, V>, K.Value: Hashable & Copyable, V.Value: Copyable {
        .init(key: key, value: value)
    }

    /// Apply separate strategies to the keys and values of a `Dictionary`.
    public static func dictionary<K: CommonDeserializationStrategy, V: CommonDeserializationStrategy>(key: K, value: V) -> DictionarySerializationStrategy<K, V> where Self == DictionarySerializationStrategy<K, V>, K.Value: Hashable & Copyable, V.Value: Copyable {
        .init(key: key, value: value)
    }

    /// Use the value's own `CommonDeserializable` conformance (the identity/passthrough strategy).
    public static func passthrough<T: CommonDeserializable & ~Copyable>() -> PassthroughSerializationStrategy<T> where Self == PassthroughSerializationStrategy<T> {
        .init()
    }

    /// Use the value's `LosslessStringConvertible` conformance, represented as a string.
    public static func losslessStringConversion<T: LosslessStringConvertible>() -> LosslessStringSerializationStrategy<T> where Self == LosslessStringSerializationStrategy<T> {
        .init()
    }
}
