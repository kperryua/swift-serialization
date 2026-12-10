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

// MARK: CommonDeserializable primitive types

extension String: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension Int: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension Int8: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension Int16: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension Int32: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension Int64: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension Int128: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension UInt: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension UInt8: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension UInt16: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension UInt32: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension UInt64: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension UInt128: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension Float: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

#if !((os(macOS) || targetEnvironment(macCatalyst)) && arch(x86_64)) // Float16 is unavailable on Intel Macs
extension Float16: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}
#endif

extension Double: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension Bool: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension Optional: CommonDeserializable where Wrapped: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        var deserializer = deserializer
        if try deserializer.deserializeNil() { return nil }
        return try deserializer.deserialize(Wrapped.self)
    }
}

extension Array: CommonDeserializable where Element: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize(from deserializer: consuming some (CommonDeserializer & ~Copyable & ~Escapable)) throws(DeserializationError) -> Self {
        var arrayDeserializer = try deserializer.beginArray()
        var result = [Element]()
        if let hint = arrayDeserializer.capacityHint {
            result.reserveCapacity(hint)
        }
        while let elementDeserializer = try arrayDeserializer.nextElement() {
            result.append(try elementDeserializer.deserialize(Element.self))
        }
        try arrayDeserializer.finish()
        return result
    }
}

extension Dictionary: CommonDeserializable where Key: SerializationStringKeyRepresentable, Value: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize(from deserializer: consuming some (CommonDeserializer & ~Copyable & ~Escapable)) throws(DeserializationError) -> Self {
        var dictDeserializer = try deserializer.beginDictionary()
        var result = [Key: Value]()
        if let hint = dictDeserializer.capacityHint {
            result.reserveCapacity(hint)
        }
        while let keyDeserializer = try dictDeserializer.nextKeyDeserializer() {
            let key = try keyDeserializer.deserializeString(Key.serializationStringKeyVisitor)
            result[key] = try dictDeserializer.nextValue().deserialize(Value.self)
        }
        try dictDeserializer.finish()
        return result
    }
}

// MARK: RawRepresentable extension

extension RawRepresentable where Self: CommonDeserializable, RawValue: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        let rawValue = try deserializer.deserialize(RawValue.self)
        guard let result = Self(rawValue: rawValue) else {
            throw DeserializationError.dataCorrupted(debugDescription: "Invalid raw value \(rawValue) for type \(Self.self)")
        }
        return result
    }
}

// MARK: stdlib adoptions

extension InlineArray: CommonDeserializable where Element: CommonDeserializable & ~Copyable {
    @inline(__always)
    @_alwaysEmitIntoClient
    public static func deserialize(from deserializer: consuming some (CommonDeserializer & ~Copyable & ~Escapable)) throws(DeserializationError) -> InlineArray<count, Element> {
        var arrayDeserializer = try deserializer.beginArray()
        let result = try InlineArray<count, Element>(initializingWith: { outputSpan throws(DeserializationError) in
            var total = 0
            while let elementDeserializer = try arrayDeserializer.nextElement() {
                total &+= 1
                // TODO: Error.
                guard total <= Self.count else { throw DeserializationError.dataCorrupted() }
                let element = try elementDeserializer.deserialize(Element.self)
                outputSpan.append(element)
            }
            guard total == Self.count else {
                // TODO: Error.
                throw DeserializationError.dataCorrupted()
            }
        })
        try arrayDeserializer.finish()
        return result
    }
}

extension Range: CommonDeserializable where Bound: CommonDeserializable {
    public static func deserialize(from deserializer: consuming some (CommonDeserializer & ~Copyable & ~Escapable)) throws(DeserializationError) -> Range {
        var arrayDeserializer = try deserializer.beginArray()
        // TODO: Deal with nils
        let lowerBound = try arrayDeserializer.deserializeNext(Bound.self)!
        let upperBound = try arrayDeserializer.deserializeNext(Bound.self)!
        try arrayDeserializer.finish()
        
        guard lowerBound <= upperBound else {
            throw DeserializationError.dataCorrupted(
              debugDescription: "Cannot initialize \(Range.self) with a lowerBound (\(lowerBound)) greater than upperBound (\(upperBound))"
            )
        }
        return self.init(uncheckedBounds: (lower: lowerBound, upper: upperBound))
    }
}

extension PartialRangeUpTo: CommonDeserializable where Bound: CommonDeserializable {
    public static func deserialize(from deserializer: consuming some (CommonDeserializer & ~Copyable & ~Escapable)) throws(DeserializationError) -> PartialRangeUpTo {
        var arrayDeserializer = try deserializer.beginArray()
        // TODO: Deal with nils
        let upperBound = try arrayDeserializer.deserializeNext(Bound.self)!
        try arrayDeserializer.finish()
        return .init(upperBound)
    }
}
