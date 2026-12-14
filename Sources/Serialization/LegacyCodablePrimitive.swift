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

/// An internal enum representing all the types that `CommonDeserializer` supports.
internal enum LegacyCodablePrimitive {
    case bool(Bool)
    case int64(Int64)
    case uint64(UInt64)
    case int128(Int128)
    case uint128(UInt128)
    case double(Double)
    case string(String)
    case bytes([UInt8])
    case null
    case dictionary([(key: String, value: LegacyCodablePrimitive)])
    case array([LegacyCodablePrimitive])
}

/// This visitor consumes and discards a value from `deserializeAny`, so it works for dictionaries whose keys are not strings.
internal struct CommonSkipVisitor: CommonDeserializationVisitor {
    typealias DeserializedValue = Void

    init() {}

    func visit(_ value: Bool) throws(DeserializationError) {}
    func visit(_ value: Int) throws(DeserializationError) {}
    func visit(_ value: Int8) throws(DeserializationError) {}
    func visit(_ value: Int16) throws(DeserializationError) {}
    func visit(_ value: Int32) throws(DeserializationError) {}
    func visit(_ value: Int64) throws(DeserializationError) {}
    func visit(_ value: Int128) throws(DeserializationError) {}
    func visit(_ value: UInt) throws(DeserializationError) {}
    func visit(_ value: UInt8) throws(DeserializationError) {}
    func visit(_ value: UInt16) throws(DeserializationError) {}
    func visit(_ value: UInt32) throws(DeserializationError) {}
    func visit(_ value: UInt64) throws(DeserializationError) {}
    func visit(_ value: UInt128) throws(DeserializationError) {}
    func visit(_ value: Float) throws(DeserializationError) {}
    func visit(_ value: Double) throws(DeserializationError) {}
    func visitString(_ value: String) throws(DeserializationError) {}
    func visitUTF8Bytes(_ buffer: UTF8Span) throws(DeserializationError) {}
    func visitBytes(_ span: RawSpan) throws(DeserializationError) {}
    func visitNone() throws(DeserializationError) {}

    func visit(deserializer: inout some CommonDictionaryDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) {
        while let key = try deserializer.nextKeyDeserializer() {
            try key.skip()
            try deserializer.nextValue().skip()
        }
    }

    func visit(deserializer: inout some CommonArrayDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) {
        while let element = try deserializer.nextElement() {
            try element.skip()
        }
    }
}

/// This visitor captures raw values from `deserializeAny` as `LegacyCodablePrimitive` values
internal struct CommonPrimitiveVisitor: CommonDeserializationVisitor {
    typealias DeserializedValue = LegacyCodablePrimitive
    
    init() {}
    
    func visit(_ value: Bool) throws(DeserializationError) -> LegacyCodablePrimitive {
        return .bool(value)
    }
    
    func visit(_ value: Int) throws(DeserializationError) -> LegacyCodablePrimitive {
        return .int64(Int64(value))
    }
    
    func visit(_ value: Int8) throws(DeserializationError) -> LegacyCodablePrimitive {
        return .int64(Int64(value))
    }
    
    func visit(_ value: Int16) throws(DeserializationError) -> LegacyCodablePrimitive {
        return .int64(Int64(value))
    }
    
    func visit(_ value: Int32) throws(DeserializationError) -> LegacyCodablePrimitive {
        return .int64(Int64(value))
    }
    
    func visit(_ value: Int64) throws(DeserializationError) -> LegacyCodablePrimitive {
        return .int64(value)
    }
    
    func visit(_ value: Int128) throws(DeserializationError) -> LegacyCodablePrimitive {
        return .int128(value)
    }
    
    func visit(_ value: UInt) throws(DeserializationError) -> LegacyCodablePrimitive {
        return .uint64(UInt64(value))
    }
    
    func visit(_ value: UInt8) throws(DeserializationError) -> LegacyCodablePrimitive {
        return .uint64(UInt64(value))
    }
    
    func visit(_ value: UInt16) throws(DeserializationError) -> LegacyCodablePrimitive {
        return .uint64(UInt64(value))
    }
    
    func visit(_ value: UInt32) throws(DeserializationError) -> LegacyCodablePrimitive {
        return .uint64(UInt64(value))
    }
    
    func visit(_ value: UInt64) throws(DeserializationError) -> LegacyCodablePrimitive {
        return .uint64(value)
    }
    
    func visit(_ value: UInt128) throws(DeserializationError) -> LegacyCodablePrimitive {
        return .uint128(value)
    }
    
    func visit(_ value: Float) throws(DeserializationError) -> LegacyCodablePrimitive {
        return .double(Double(value))
    }
    
    func visit(_ value: Double) throws(DeserializationError) -> LegacyCodablePrimitive {
        return .double(value)
    }
    
    func visitString(_ value: String) throws(DeserializationError) -> LegacyCodablePrimitive {
        return .string(value)
    }
    
    func visitUTF8Bytes(_ buffer: UTF8Span) throws(DeserializationError) -> LegacyCodablePrimitive {
        let string = String(copying: buffer)
        return .string(string)
    }
    
    func visitBytes(_ span: RawSpan) throws(DeserializationError) -> LegacyCodablePrimitive {
        return .bytes(span.withUnsafeBytes { [UInt8]($0) })
    }
    
    func visit(deserializer: inout some CommonDictionaryDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> LegacyCodablePrimitive {
        var result: [(key: String, value: LegacyCodablePrimitive)] = []
        
        while let key = try deserializer.nextKey() {
            let element = try deserializer.nextValue().deserializeAny(CommonPrimitiveVisitor())
            result.append((key: key, value: element))
        }
        
        return .dictionary(result)
    }
    
    func visit(deserializer: inout some CommonArrayDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> LegacyCodablePrimitive {
        var result: [LegacyCodablePrimitive] = []
        
        while let elementDeserializer = try deserializer.nextElement() {
            result.append(try elementDeserializer.deserializeAny(CommonPrimitiveVisitor()))
        }
        
        return .array(result)
    }
    
    func visitNone() throws(DeserializationError) -> LegacyCodablePrimitive {
        return .null
    }
}

#if !hasFeature(Embedded)
/// Conformance that allows deserialization Decodable types in a CommonDeserializer.
extension LegacyCodablePrimitive: AdaptableDecodableValue {
    typealias ArrayIterator = Array<LegacyCodablePrimitive>.Iterator
    
    func decodeNil(context: AdaptorDecodableValueContext<LegacyCodablePrimitive>) -> Bool {
        if case .null = self {
            return true
        }
        return false
    }
    
    func decode(_ type: Bool.Type, context: AdaptorDecodableValueContext<LegacyCodablePrimitive>) throws -> Bool {
        if case .bool(let value) = self {
            return value
        }
        throw DeserializationError.dataCorrupted(message: "Expected Bool but found \(self)")
    }
    
    func decode(_ type: Int.Type, context: AdaptorDecodableValueContext<LegacyCodablePrimitive>) throws -> Int {
        switch self {
        case .int64(let value):
            guard let result = Int(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "Int64 value \(value) cannot be represented as Int")
            }
            return result
        case .uint64(let value):
            guard let result = Int(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "UInt64 value \(value) cannot be represented as Int")
            }
            return result
        case .int128(let value):
            guard let result = Int(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "Int128 value \(value) cannot be represented as Int")
            }
            return result
        case .uint128(let value):
            guard let result = Int(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "UInt128 value \(value) cannot be represented as Int")
            }
            return result
        default:
            throw DeserializationError.dataCorrupted(message: "Expected integer but found \(self)")
        }
    }
    
    func decode(_ type: Int8.Type, context: AdaptorDecodableValueContext<LegacyCodablePrimitive>) throws -> Int8 {
        switch self {
        case .int64(let value):
            guard let result = Int8(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "Int64 value \(value) cannot be represented as Int8")
            }
            return result
        case .uint64(let value):
            guard let result = Int8(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "UInt64 value \(value) cannot be represented as Int8")
            }
            return result
        case .int128(let value):
            guard let result = Int8(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "Int128 value \(value) cannot be represented as Int8")
            }
            return result
        case .uint128(let value):
            guard let result = Int8(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "UInt128 value \(value) cannot be represented as Int8")
            }
            return result
        default:
            throw DeserializationError.dataCorrupted(message: "Expected integer but found \(self)")
        }
    }
    
    func decode(_ type: Int16.Type, context: AdaptorDecodableValueContext<LegacyCodablePrimitive>) throws -> Int16 {
        switch self {
        case .int64(let value):
            guard let result = Int16(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "Int64 value \(value) cannot be represented as Int16")
            }
            return result
        case .uint64(let value):
            guard let result = Int16(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "UInt64 value \(value) cannot be represented as Int16")
            }
            return result
        case .int128(let value):
            guard let result = Int16(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "Int128 value \(value) cannot be represented as Int16")
            }
            return result
        case .uint128(let value):
            guard let result = Int16(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "UInt128 value \(value) cannot be represented as Int16")
            }
            return result
        default:
            throw DeserializationError.dataCorrupted(message: "Expected integer but found \(self)")
        }
    }
    
    func decode(_ type: Int32.Type, context: AdaptorDecodableValueContext<LegacyCodablePrimitive>) throws -> Int32 {
        switch self {
        case .int64(let value):
            guard let result = Int32(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "Int64 value \(value) cannot be represented as Int32")
            }
            return result
        case .uint64(let value):
            guard let result = Int32(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "UInt64 value \(value) cannot be represented as Int32")
            }
            return result
        case .int128(let value):
            guard let result = Int32(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "Int128 value \(value) cannot be represented as Int32")
            }
            return result
        case .uint128(let value):
            guard let result = Int32(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "UInt128 value \(value) cannot be represented as Int32")
            }
            return result
        default:
            throw DeserializationError.dataCorrupted(message: "Expected integer but found \(self)")
        }
    }
    
    func decode(_ type: Int64.Type, context: AdaptorDecodableValueContext<LegacyCodablePrimitive>) throws -> Int64 {
        switch self {
        case .int64(let value):
            return value
        case .uint64(let value):
            guard let result = Int64(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "UInt64 value \(value) cannot be represented as Int64")
            }
            return result
        case .int128(let value):
            guard let result = Int64(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "Int128 value \(value) cannot be represented as Int64")
            }
            return result
        case .uint128(let value):
            guard let result = Int64(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "UInt128 value \(value) cannot be represented as Int64")
            }
            return result
        default:
            throw DeserializationError.dataCorrupted(message: "Expected integer but found \(self)")
        }
    }
    
    func decode(_ type: Int128.Type, context: AdaptorDecodableValueContext<LegacyCodablePrimitive>) throws -> Int128 {
        switch self {
        case .int64(let value):
            return Int128(value)
        case .uint64(let value):
            return Int128(value)
        case .int128(let value):
            return value
        case .uint128(let value):
            guard let result = Int128(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "UInt128 value \(value) cannot be represented as Int128")
            }
            return result
        default:
            throw DeserializationError.dataCorrupted(message: "Expected integer but found \(self)")
        }
    }
    
    func decode(_ type: UInt.Type, context: AdaptorDecodableValueContext<LegacyCodablePrimitive>) throws -> UInt {
        switch self {
        case .int64(let value):
            guard let result = UInt(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "Int64 value \(value) cannot be represented as UInt")
            }
            return result
        case .uint64(let value):
            guard let result = UInt(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "UInt64 value \(value) cannot be represented as UInt")
            }
            return result
        case .int128(let value):
            guard let result = UInt(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "Int128 value \(value) cannot be represented as UInt")
            }
            return result
        case .uint128(let value):
            guard let result = UInt(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "UInt128 value \(value) cannot be represented as UInt")
            }
            return result
        default:
            throw DeserializationError.dataCorrupted(message: "Expected integer but found \(self)")
        }
    }
    
    func decode(_ type: UInt8.Type, context: AdaptorDecodableValueContext<LegacyCodablePrimitive>) throws -> UInt8 {
        switch self {
        case .int64(let value):
            guard let result = UInt8(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "Int64 value \(value) cannot be represented as UInt8")
            }
            return result
        case .uint64(let value):
            guard let result = UInt8(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "UInt64 value \(value) cannot be represented as UInt8")
            }
            return result
        case .int128(let value):
            guard let result = UInt8(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "Int128 value \(value) cannot be represented as UInt8")
            }
            return result
        case .uint128(let value):
            guard let result = UInt8(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "UInt128 value \(value) cannot be represented as UInt8")
            }
            return result
        default:
            throw DeserializationError.dataCorrupted(message: "Expected integer but found \(self)")
        }
    }
    
    func decode(_ type: UInt16.Type, context: AdaptorDecodableValueContext<LegacyCodablePrimitive>) throws -> UInt16 {
        switch self {
        case .int64(let value):
            guard let result = UInt16(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "Int64 value \(value) cannot be represented as UInt16")
            }
            return result
        case .uint64(let value):
            guard let result = UInt16(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "UInt64 value \(value) cannot be represented as UInt16")
            }
            return result
        case .int128(let value):
            guard let result = UInt16(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "Int128 value \(value) cannot be represented as UInt16")
            }
            return result
        case .uint128(let value):
            guard let result = UInt16(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "UInt128 value \(value) cannot be represented as UInt16")
            }
            return result
        default:
            throw DeserializationError.dataCorrupted(message: "Expected integer but found \(self)")
        }
    }
    
    func decode(_ type: UInt32.Type, context: AdaptorDecodableValueContext<LegacyCodablePrimitive>) throws -> UInt32 {
        switch self {
        case .int64(let value):
            guard let result = UInt32(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "Int64 value \(value) cannot be represented as UInt32")
            }
            return result
        case .uint64(let value):
            guard let result = UInt32(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "UInt64 value \(value) cannot be represented as UInt32")
            }
            return result
        case .int128(let value):
            guard let result = UInt32(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "Int128 value \(value) cannot be represented as UInt32")
            }
            return result
        case .uint128(let value):
            guard let result = UInt32(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "UInt128 value \(value) cannot be represented as UInt32")
            }
            return result
        default:
            throw DeserializationError.dataCorrupted(message: "Expected integer but found \(self)")
        }
    }
    
    func decode(_ type: UInt64.Type, context: AdaptorDecodableValueContext<LegacyCodablePrimitive>) throws -> UInt64 {
        switch self {
        case .int64(let value):
            guard let result = UInt64(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "Int64 value \(value) cannot be represented as UInt64")
            }
            return result
        case .uint64(let value):
            return value
        case .int128(let value):
            guard let result = UInt64(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "Int128 value \(value) cannot be represented as UInt64")
            }
            return result
        case .uint128(let value):
            guard let result = UInt64(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "UInt128 value \(value) cannot be represented as UInt64")
            }
            return result
        default:
            throw DeserializationError.dataCorrupted(message: "Expected integer but found \(self)")
        }
    }
    
    func decode(_ type: UInt128.Type, context: AdaptorDecodableValueContext<LegacyCodablePrimitive>) throws -> UInt128 {
        switch self {
        case .int64(let value):
            guard let result = UInt128(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "Int64 value \(value) cannot be represented as UInt128")
            }
            return result
        case .uint64(let value):
            return UInt128(value)
        case .int128(let value):
            guard let result = UInt128(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "Int128 value \(value) cannot be represented as UInt128")
            }
            return result
        case .uint128(let value):
            return value
        default:
            throw DeserializationError.dataCorrupted(message: "Expected integer but found \(self)")
        }
    }
    
    func decode(_ type: Float.Type, context: AdaptorDecodableValueContext<LegacyCodablePrimitive>) throws -> Float {
        if case .double(let value) = self {
            guard let result = Float(exactly: value) else {
                throw DeserializationError.dataCorrupted(message: "Double value \(value) cannot be represented as Float")
            }
            return result
        }
        throw DeserializationError.dataCorrupted(message: "Expected Double but found \(self)")
    }
    
    func decode(_ type: Double.Type, context: AdaptorDecodableValueContext<LegacyCodablePrimitive>) throws -> Double {
        if case .double(let value) = self {
            return value
        }
        throw DeserializationError.dataCorrupted(message: "Expected Double but found \(self)")
    }
    
    func decode(_ type: String.Type, context: AdaptorDecodableValueContext<LegacyCodablePrimitive>) throws -> String {
        if case .string(let value) = self {
            return value
        }
        throw DeserializationError.dataCorrupted(message: "Expected String but found \(self)")
    }
    
    func decode<U: Decodable>(_ type: U.Type, context: AdaptorDecodableValueContext<LegacyCodablePrimitive>) throws -> U {
        // For generic Decodable types, we need to recursively create an AdaptorDecoder
        let deserializer = AdaptorDecoder(value: self, decoderContext: context.decoderContext, codingPath: context.codingPath)
        do {
            return try U(from: deserializer)
        } catch {
            // Convert any error to DeserializationError.unsupportedType
            throw DeserializationError.dataCorrupted(message: "Failed to deserialize \(U.self): \(error)")
        }
    }
    
    func makeDictionary(context: AdaptorDecodableValueContext<LegacyCodablePrimitive>) throws -> [String : LegacyCodablePrimitive] {
        if case .dictionary(let keyValuePairs) = self {
            var result: [String: LegacyCodablePrimitive] = [:]
            for pair in keyValuePairs {
                result[pair.key] = pair.value
            }
            return result
        }
        throw DeserializationError.dataCorrupted(message: "Expected dictionary but found \(self)")
    }
    
    func makeArrayIterator(context: AdaptorDecodableValueContext<LegacyCodablePrimitive>) throws -> (Array<LegacyCodablePrimitive>.Iterator, countHint: Int?) {
        if case .array(let elements) = self {
            return (elements.makeIterator(), elements.count)
        }
        throw DeserializationError.dataCorrupted(message: "Expected array but found \(self)")
    }
}
#endif
