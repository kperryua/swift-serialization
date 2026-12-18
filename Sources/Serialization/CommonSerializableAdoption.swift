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

// MARK: CommonSerializable primitive types

extension String: CommonSerializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension Int: CommonSerializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension Int8: CommonSerializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension Int16: CommonSerializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension Int32: CommonSerializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension Int64: CommonSerializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension Int128: CommonSerializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension UInt: CommonSerializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension UInt8: CommonSerializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension UInt16: CommonSerializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension UInt32: CommonSerializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension UInt64: CommonSerializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension UInt128: CommonSerializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension Float: CommonSerializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

#if !((os(macOS) || targetEnvironment(macCatalyst)) && arch(x86_64)) // Float16 is unavailable on Intel Macs
extension Float16: CommonSerializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self)
    }
}
#endif

extension Double: CommonSerializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension Bool: CommonSerializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension Dictionary: CommonSerializable where Key: CommonSerializable, Value: CommonSerializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serializeDictionary(self)
    }
}

extension Array: CommonSerializable where Element: CommonSerializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        // An empty Array shares storage that is only 4-aligned on wasm32: `span` would trap for
        // 8-aligned elements.
        if isEmpty {
            let array = try serializer.beginArray(elementCount: 0)
            try array.finish()
            return
        }
        let span = self.span
        var array = try serializer.beginArray(elementCount: span.count)
        try array.serializeElements(span)
        try array.finish()
    }
}

extension ContiguousArray: CommonSerializable where Element: CommonSerializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        // An empty Array shares storage that is only 4-aligned on wasm32: `span` would trap for
        // 8-aligned elements.
        if isEmpty {
            let array = try serializer.beginArray(elementCount: 0)
            try array.finish()
            return
        }
        let span = self.span
        var array = try serializer.beginArray(elementCount: span.count)
        try array.serializeElements(span)
        try array.finish()
    }
}

#if compiler(>=6.4)
@available(anyAppleOS 27.0, *)
extension UniqueArray: CommonSerializable where Element: CommonSerializable & ~Copyable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        let span = self.span
        var array = try serializer.beginArray(elementCount: span.count)
        try array.serializeElements(span)
        try array.finish()
    }
}
#endif

extension Optional: CommonSerializable where Wrapped: CommonSerializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        switch self {
        case .none: try serializer.serializeNil()
        case .some(let wrapped): try wrapped.serialize(to: serializer)
        }
    }
}

// MARK: RawRepresentable extension

extension RawRepresentable where Self: CommonSerializable, RawValue: CommonSerializable {
    @inline(__always)
    @_alwaysEmitIntoClient
    public func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(rawValue)
    }
}

// MARK: stdlib adoptions

extension InlineArray: CommonSerializable where Element: CommonSerializable & ~Copyable {
    @inline(__always)
    @_alwaysEmitIntoClient
    public func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        let span = self.span
        var array = try serializer.beginArray(elementCount: span.count)
        try array.serializeElements(span)
        try array.finish()
    }
}

extension Range: CommonSerializable where Bound: CommonSerializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        var arraySerializer = try serializer.beginArray(elementCount: 2)
        try arraySerializer.serialize(lowerBound)
        try arraySerializer.serialize(upperBound)
        try arraySerializer.finish()
    }
}

extension PartialRangeUpTo: CommonSerializable where Bound: CommonSerializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        var arraySerializer = try serializer.beginArray(elementCount: 1)
        try arraySerializer.serialize(upperBound)
        try arraySerializer.finish()
    }
}

// TODO: Etc.
