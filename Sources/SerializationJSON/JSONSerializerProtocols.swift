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

/// Types that can be serialized to JSON.
public protocol JSONSerializable: ~Copyable {
    func serialize<S: JSONSerializerProtocol & ~Copyable & ~Escapable>(to serializer: consuming S) throws(SerializationError)
}

/// Types that can be serialized to JSON with a context.
public protocol JSONSerializableWithContext: ~Copyable {
    associatedtype JSONSerializationContext: ~Copyable & ~Escapable
    func serialize<S: JSONSerializerProtocol & ~Copyable & ~Escapable>(to serializer: consuming S, context: inout JSONSerializationContext) throws(SerializationError)
}

// Convenience for Copyable contexts - allows static member syntax
extension JSONSerializableWithContext where Self: ~Copyable, JSONSerializationContext: Copyable {
    @inline(__always)
    @_alwaysEmitIntoClient
    public func serialize<S: JSONSerializerProtocol & ~Copyable & ~Escapable>(to serializer: consuming S, context: JSONSerializationContext) throws(SerializationError) {
        var mutableContext = context
        try self.serialize(to: serializer, context: &mutableContext)
    }
}

/// A serializer that produces JSON, or a JSON-shaped value such as ``JSONPrimitive``.
///
/// `JSONSerializable` types are generic over this protocol. `JSONDirectSerializer`, which writes JSON text, is the
/// primary conformer. `JSONSerializer`'s entry points are inlinable, so serializing a value to JSON text specializes
/// the value's `serialize(to:)` for `JSONDirectSerializer` in the client module.
public protocol JSONSerializerProtocol: CommonSerializer, ~Copyable, ~Escapable where
    ArraySerializer: JSONArraySerializer & ~Copyable & ~Escapable,
    DictionarySerializer: JSONDictionarySerializer & ~Copyable & ~Escapable,
    StructSerializer: JSONDictionarySerializer & ~Copyable & ~Escapable
{
    /// Serializes a number whose text is already in JSON number syntax, without rounding it through a native type.
    consuming func serialize(arbitraryPrecisionNumber: UTF8Span) throws(SerializationError)
}

extension JSONSerializerProtocol where Self: ~Copyable & ~Escapable {
    @inline(__always)
    @_alwaysEmitIntoClient
    public consuming func serialize<T: JSONSerializable & ~Copyable>(_ value: borrowing T) throws(SerializationError) {
        try value.serialize(to: self)
    }

    @inline(__always)
    @_alwaysEmitIntoClient
    public consuming func serialize<T: JSONSerializable & CommonSerializable & ~Copyable>(_ value: borrowing T) throws(SerializationError) {
        try Self.serializeAsJSON(value, to: self)
    }

    @inline(__always)
    @_alwaysEmitIntoClient
    public consuming func serialize<T: JSONSerializable & CommonSerializable>(_ value: borrowing T) throws(SerializationError) {
        try Self.serializeAsJSON(value, to: self)
    }

    // Picks the `JSONSerializable` path for types that are also `CommonSerializable`.
    @_transparent
    @_alwaysEmitIntoClient
    public static func serializeAsJSON<T: JSONSerializable & ~Copyable>(_ value: borrowing T, to serializer: consuming Self) throws(SerializationError) {
        try serializer.serialize(value)
    }

    /// Convenience: begins a dictionary without a pair count.
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(copy self)
    public consuming func beginDictionary() throws(SerializationError) -> DictionarySerializer {
        try self.beginDictionary(pairCount: nil)
    }

    /// Convenience: begins an array without an element count.
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(copy self)
    public consuming func beginArray() throws(SerializationError) -> ArraySerializer {
        try self.beginArray(elementCount: nil)
    }

    /// Convenience: serialize using an explicit context (inout version for stateful contexts).
    @inline(__always)
    @_alwaysEmitIntoClient
    public consuming func serialize<T: JSONSerializableWithContext & ~Copyable>(_ value: borrowing T, context: inout T.JSONSerializationContext) throws(SerializationError) {
        try value.serialize(to: self, context: &context)
    }

    /// Convenience: serialize using an explicit context (copyable version for static member syntax).
    /// This enables clean syntax: `serializer.serialize(date, context: .iso8601)`
    @inline(__always)
    @_alwaysEmitIntoClient
    public consuming func serialize<T: JSONSerializableWithContext & ~Copyable>(_ value: borrowing T, context: T.JSONSerializationContext) throws(SerializationError) where T.JSONSerializationContext: Copyable {
        try value.serialize(to: self, context: context)
    }

    /// Serializes a dictionary inside `closure`.
    @inline(__always)
    @_alwaysEmitIntoClient
    public consuming func serializeDictionary(_ closure: (inout DictionarySerializer) throws(SerializationError) -> Void) throws(SerializationError) {
        var serializer = try self.beginDictionary()
        try closure(&serializer)
        try serializer.finish()
    }

    /// Serializes an array inside `closure`.
    @inline(__always)
    @_alwaysEmitIntoClient
    public consuming func serializeArray(_ closure: (inout ArraySerializer) throws(SerializationError) -> Void) throws(SerializationError) {
        var serializer = try self.beginArray()
        try closure(&serializer)
        try serializer.finish()
    }
}

/// Serializes the entries of a JSON object (a struct, a dictionary or an enum case's associated values).
public protocol JSONDictionarySerializer: CommonStructSerializer, CommonDictionarySerializer, ~Copyable, ~Escapable where
    ValueSerializer: JSONSerializerProtocol & ~Copyable & ~Escapable
{
    /// Like `valueSerializer(forKey:)`, but `checkForEscapes: false` promises that `key` needs no escaping, which
    /// lets the serializer copy its bytes straight to the output.
    @_lifetime(&self, copy key)
    mutating func valueSerializer(forKey key: UTF8Span, checkForEscapes: Bool) throws(SerializationError) -> ValueSerializer
}

extension JSONDictionarySerializer where Self: ~Copyable & ~Escapable {
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func serialize(key: UTF8Span, checkForEscapes: Bool, valueSerializer: (consuming ValueSerializer) throws(SerializationError) -> Void) throws(SerializationError) {
        try valueSerializer(try self.valueSerializer(forKey: key, checkForEscapes: checkForEscapes))
    }

    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func serialize(field: some JSONOptimizedSerializationField, valueSerializer: (consuming ValueSerializer) throws(SerializationError) -> Void) throws(SerializationError) {
        try field.withUTF8Span { span throws(SerializationError) in
            try valueSerializer(try self.valueSerializer(forKey: span, checkForEscapes: false))
        }
    }

    /// Convenience: serialize a JSONSerializable value for a key.
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func serialize<T: JSONSerializable & ~Copyable>(key: UTF8Span, checkForEscapes: Bool = true, value: borrowing T) throws(SerializationError) {
        try self.valueSerializer(forKey: key, checkForEscapes: checkForEscapes).serialize(value)
    }

    /// Convenience: serialize a JSONSerializable value for a key.
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func serialize<T: JSONSerializable & ~Copyable>(key: String, value: borrowing T) throws(SerializationError) {
        let span = key.utf8Span
        try self.valueSerializer(forKey: span, checkForEscapes: true).serialize(value)
        withExtendedLifetime(span) {}
    }

    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func serialize<T: JSONSerializable & ~Copyable>(field: some SerializationField, value: borrowing T) throws(SerializationError) {
        try field.withUTF8Span { span throws(SerializationError) in
            try self.valueSerializer(forKey: span, checkForEscapes: true).serialize(value)
        }
    }

    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func serialize<T: JSONSerializable & ~Copyable>(field: some JSONOptimizedSerializationField, value: borrowing T) throws(SerializationError) {
        try field.withUTF8Span { span throws(SerializationError) in
            try self.valueSerializer(forKey: span, checkForEscapes: false).serialize(value)
        }
    }

#if !hasFeature(Embedded)
    /// Convenience: serialize an Encodable value for a key.
    @_disfavoredOverload
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func serialize<T: Encodable>(key: UTF8Span, checkForEscapes: Bool = true, value: T) throws(SerializationError) {
        try self.valueSerializer(forKey: key, checkForEscapes: checkForEscapes).serialize(value)
    }
#endif
}

/// Serializes the elements of a JSON array.
public protocol JSONArraySerializer: CommonArraySerializer, ~Copyable, ~Escapable where
    ElementSerializer: JSONSerializerProtocol & ~Copyable & ~Escapable
{ }

extension JSONArraySerializer where Self: ~Copyable & ~Escapable {
    /// Convenience: serialize a JSONSerializable value.
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func serialize<T: JSONSerializable & ~Copyable>(_ value: borrowing T) throws(SerializationError) {
        try self.elementSerializer().serialize(value)
    }
}

public protocol JSONOptimizedSerializationField: StaticStringSerializationField, ~Escapable {
    // TODO: Ideally we'd only allow this to be created for keys that don't require escapes, but it'd need to be constant-folded.
}

public extension JSONOptimizedSerializationField where Self: JSONOptimizedDeserializationField, Self: ~Escapable {
    @_alwaysEmitIntoClient
    @inline(__always)
    func withUTF8Span<T: ~Copyable, E>(_ closure: (UTF8Span) throws(E) -> T) throws(E) -> T {
        try self.staticString.withUTF8SpanForSerializable(closure)
    }
}


// Adoptions:

extension String: JSONSerializable {
    @inlinable
    public func serialize<S: JSONSerializerProtocol & ~Copyable & ~Escapable>(to serializer: consuming S) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension Int: JSONSerializable {
    @inlinable
    public func serialize<S: JSONSerializerProtocol & ~Copyable & ~Escapable>(to serializer: consuming S) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension Int8: JSONSerializable {
    @inlinable
    public func serialize<S: JSONSerializerProtocol & ~Copyable & ~Escapable>(to serializer: consuming S) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension Int16: JSONSerializable {
    @inlinable
    public func serialize<S: JSONSerializerProtocol & ~Copyable & ~Escapable>(to serializer: consuming S) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension Int32: JSONSerializable {
    @inlinable
    public func serialize<S: JSONSerializerProtocol & ~Copyable & ~Escapable>(to serializer: consuming S) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension Int64: JSONSerializable {
    @inlinable
    public func serialize<S: JSONSerializerProtocol & ~Copyable & ~Escapable>(to serializer: consuming S) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension Int128: JSONSerializable {
    @inlinable
    public func serialize<S: JSONSerializerProtocol & ~Copyable & ~Escapable>(to serializer: consuming S) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension UInt: JSONSerializable {
    @inlinable
    public func serialize<S: JSONSerializerProtocol & ~Copyable & ~Escapable>(to serializer: consuming S) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension UInt8: JSONSerializable {
    @inlinable
    public func serialize<S: JSONSerializerProtocol & ~Copyable & ~Escapable>(to serializer: consuming S) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension UInt16: JSONSerializable {
    @inlinable
    public func serialize<S: JSONSerializerProtocol & ~Copyable & ~Escapable>(to serializer: consuming S) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension UInt32: JSONSerializable {
    @inlinable
    public func serialize<S: JSONSerializerProtocol & ~Copyable & ~Escapable>(to serializer: consuming S) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension UInt64: JSONSerializable {
    @inlinable
    public func serialize<S: JSONSerializerProtocol & ~Copyable & ~Escapable>(to serializer: consuming S) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension UInt128: JSONSerializable {
    @inlinable
    public func serialize<S: JSONSerializerProtocol & ~Copyable & ~Escapable>(to serializer: consuming S) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension Float: JSONSerializable {
    @inlinable
    public func serialize<S: JSONSerializerProtocol & ~Copyable & ~Escapable>(to serializer: consuming S) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

#if !((os(macOS) || targetEnvironment(macCatalyst)) && arch(x86_64)) // Float16 is unavailable on Intel Macs
extension Float16: JSONSerializable {
    @inlinable
    public func serialize<S: JSONSerializerProtocol & ~Copyable & ~Escapable>(to serializer: consuming S) throws(SerializationError) {
        try serializer.serialize(self)
    }
}
#endif

extension Double: JSONSerializable {
    @inlinable
    public func serialize<S: JSONSerializerProtocol & ~Copyable & ~Escapable>(to serializer: consuming S) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension Bool: JSONSerializable {
    @inlinable
    public func serialize<S: JSONSerializerProtocol & ~Copyable & ~Escapable>(to serializer: consuming S) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension Optional: JSONSerializable where Wrapped: JSONSerializable {
    @inlinable
    public func serialize<S: JSONSerializerProtocol & ~Copyable & ~Escapable>(to serializer: consuming S) throws(SerializationError) {
        switch self {
        case .none: try serializer.serializeNil()
        case .some(let wrapped): try wrapped.serialize(to: serializer)
        }
    }
}

extension Array: JSONSerializable where Element: JSONSerializable {
    @inlinable
    public func serialize<S: JSONSerializerProtocol & ~Copyable & ~Escapable>(to serializer: consuming S) throws(SerializationError) {
        var arraySerializer = try serializer.beginArray()
        for element in self {
            try arraySerializer.serialize(element)
        }
        try arraySerializer.finish()
    }
}

extension Dictionary: JSONSerializable where Key: SerializationStringKeyRepresentable, Value: JSONSerializable {
    @inlinable
    public func serialize<S: JSONSerializerProtocol & ~Copyable & ~Escapable>(to serializer: consuming S) throws(SerializationError) {
        var dictSerializer = try serializer.beginDictionary(pairCount: count)
        for (key, value) in self {
            try key.withSerializationStringUTF8Span { utf8Span throws(SerializationError) in
                try dictSerializer.serialize(key: utf8Span, value: value)
            }
        }
        try dictSerializer.finish()
    }
}

// MARK: RawRepresentable extension

extension RawRepresentable where Self: JSONSerializable, RawValue: JSONSerializable {
    @inline(__always)
    @_alwaysEmitIntoClient
    public func serialize<S: JSONSerializerProtocol & ~Copyable & ~Escapable>(to serializer: consuming S) throws(SerializationError) {
        try serializer.serialize(rawValue)
    }
}

// MARK: stdlib adoptions

extension InlineArray: JSONSerializable where Element: JSONSerializable & ~Copyable {
    @inline(__always)
    @_alwaysEmitIntoClient
    public func serialize<S: JSONSerializerProtocol & ~Copyable & ~Escapable>(to serializer: consuming S) throws(SerializationError) {
        var arraySerializer = try serializer.beginArray(elementCount: count)
        for i in indices {
            try arraySerializer.serialize(self[i])
        }
        try arraySerializer.finish()
    }
}

extension Range: JSONSerializable where Bound: JSONSerializable {
    @inlinable
    public func serialize<S: JSONSerializerProtocol & ~Copyable & ~Escapable>(to serializer: consuming S) throws(SerializationError) {
        var arraySerializer = try serializer.beginArray(elementCount: 2)
        try arraySerializer.serialize(lowerBound)
        try arraySerializer.serialize(upperBound)
        try arraySerializer.finish()
    }
}

extension PartialRangeUpTo: JSONSerializable where Bound: JSONSerializable {
    @inlinable
    public func serialize<S: JSONSerializerProtocol & ~Copyable & ~Escapable>(to serializer: consuming S) throws(SerializationError) {
        var arraySerializer = try serializer.beginArray(elementCount: 1)
        try arraySerializer.serialize(upperBound)
        try arraySerializer.finish()
    }
}
