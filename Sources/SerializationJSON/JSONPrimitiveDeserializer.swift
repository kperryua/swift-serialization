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

#if canImport(CollectionsInternal)
internal import CollectionsInternal
#elseif canImport(OrderedCollections)
internal import OrderedCollections
#endif

public struct JSONPrimitiveDeserializer: JSONDeserializerProtocol {
    public typealias Options = JSONDeserializer.Options
    
    // Structures with container nesting deeper than this limit are not valid.
    @usableFromInline
    internal static var maximumRecursionDepth: Int { 512 }
    
    @usableFromInline
    internal var value: JSONPrimitive
    
    @usableFromInline
    internal let options: Options
    
    @usableFromInline
    internal var depth: Int
    
    public internal(set) var structurePath: StructurePath
    
    public init(keysAndValues: JSONIntermediateKeyValueStorage, structurePath: StructurePath) {
        self.value = .dictionary(keysAndValues.storage)
        self.options = keysAndValues.options
        self.structurePath = structurePath
        self.depth = 0
    }
    
    // TODO: Public?
    public init(value: JSONPrimitive, options: Options = .init()) {
        self.value = value
        self.options = options
        self.structurePath = .init([])
        self.depth = 0
    }
    
    @usableFromInline
    internal init(value: JSONPrimitive, options: Options, structurePath: StructurePath) {
        self.value = value
        self.options = options
        self.structurePath = structurePath
        self.depth = 0
    }
    
    @usableFromInline
    internal init(value: JSONPrimitive, options: Options, structurePath: StructurePath, depth: Int) {
        self.value = value
        self.options = options
        self.structurePath = structurePath
        self.depth = depth
    }
    
    public struct StructDeserializer: CommonDictionaryDeserializer, CommonStructDeserializer, JSONDictionaryDeserializer, ~Copyable {
        public typealias FieldDeserializer = JSONPrimitiveDeserializer.FieldDeserializer
        public typealias ValueDeserializer = JSONPrimitiveDeserializer
        public typealias KeyDeserializer = JSONPrimitiveDeserializer
        
        internal var dictionary: OrderedDictionary<String, JSONPrimitive>
        
        internal let options: Options
        internal let depth: Int
        
        public let capacityHint: Int?
        public let structurePath: StructurePath
        
        init(elements: some Sequence<(key: String, value: JSONPrimitive)>, options: Options, structurePath: StructurePath, depth: Int = 0) throws(DeserializationError) {
            // Check depth limit before creating container
            guard depth < JSONPrimitiveDeserializer.maximumRecursionDepth else {
                throw .dataCorrupted(message: "Too many nested arrays or dictionaries")
            }
            
            // TODO: I'm not exactly convinced this is right. We're hiding duplicate fields from the client that they would have seen with the parser variant.
            self.dictionary = OrderedDictionary(elements, uniquingKeysWith: { (existing, new) in existing })
            self.capacityHint = self.dictionary.count
            self.options = options
            self.structurePath = structurePath
            self.depth = depth + 1
        }
        
        init(dictionary: OrderedDictionary<String, JSONPrimitive>, options: Options, structurePath: StructurePath, depth: Int = 0) throws(DeserializationError) {
            // Check depth limit before creating container
            guard depth < JSONPrimitiveDeserializer.maximumRecursionDepth else {
                throw .dataCorrupted(message: "Too many nested arrays or dictionaries")
            }
            
            self.dictionary = dictionary
            self.capacityHint = self.dictionary.count
            self.options = options
            self.structurePath = structurePath
            self.depth = depth + 1
        }
                
        // The entry whose key was handed out and whose value hasn't been.
        private var pending: (key: String, value: JSONPrimitive)?
        
        private mutating func takeFirst() -> (key: String, value: JSONPrimitive)? {
            guard let (key, value) = dictionary.elements.first else { return nil }
            dictionary.elements.removeFirst()
            return (key, value)
        }
        
        public mutating func expectField(required: Bool, matchingClosure: (UTF8Span) -> Bool, optimizedSafeStringKey: JSONSafeStringKey?) throws(DeserializationError) -> JSONPrimitiveDeserializer? {
            guard let (key, value) = dictionary.elements.first else {
                return nil
            }
            
            let matches: Bool
            if let safeStringKey = optimizedSafeStringKey {
                matches = key == safeStringKey.string.description
            } else {
                matches = matchingClosure(key.utf8Span)
            }
            
            guard matches else {
                return nil
            }
            
            dictionary.elements.removeFirst()
            return JSONPrimitiveDeserializer(value: value, options: self.options, structurePath: self.structurePath.appending(key), depth: self.depth)
        }
        
        public mutating func nextField() throws(DeserializationError) -> FieldDeserializer? {
            guard let entry = takeFirst() else { return nil }
            pending = entry
            return FieldDeserializer(string: entry.key)
        }
        
        public mutating func nextKey() throws(DeserializationError) -> String? {
            guard let entry = takeFirst() else { return nil }
            pending = entry
            return entry.key
        }
        
        public mutating func nextKeyDeserializer() throws(DeserializationError) -> JSONPrimitiveDeserializer? {
            guard let entry = takeFirst() else { return nil }
            pending = entry
            return JSONPrimitiveDeserializer(value: .string(entry.key), options: self.options, structurePath: self.structurePath.appending(entry.key), depth: self.depth)
        }
        
        public mutating func nextValue() throws(DeserializationError) -> JSONPrimitiveDeserializer {
            guard let (key, value) = pending else {
                preconditionFailure("nextValue() must follow nextField(), nextKey() or nextKeyDeserializer()")
            }
            pending = nil
            return JSONPrimitiveDeserializer(value: value, options: self.options, structurePath: self.structurePath.appending(key), depth: self.depth)
        }
        
        public mutating func remainingFieldsDeserializer() throws(DeserializationError) -> JSONPrimitiveDeserializer {
            // TODO: Is this the right behavior with regards to the diictionary? Should we empty the dictionary after this?
            JSONPrimitiveDeserializer(value: .dictionary(Array(self.dictionary)), options: self.options, structurePath: self.structurePath, depth: self.depth)
        }
        
        public consuming func finish() throws(DeserializationError) { }
        
        public func prepareIntermediateValueStorage() -> JSONIntermediateKeyValueStorage {
            .init(options: self.options)
        }
    }
    
    public struct FieldDeserializer: CommonFieldDeserializer, JSONFieldDeserializer {
        @usableFromInline
        internal var string: String
        
        @_alwaysEmitIntoClient
        @inlinable
        public func deserialize<T: DeserializationField>(_: T.Type) throws(DeserializationError) -> T {
            return try T.field(for: string)
        }
        
        @inlinable
        public func matches(_ field: some DeserializationField) -> Bool {
            return field.matches(self.string)
        }

    }
    
    public struct ArrayDeserializer: CommonArrayDeserializer, JSONArrayDeserializer, ~Copyable {
        public typealias ElementDeserializer = JSONPrimitiveDeserializer
        
        let array: [JSONPrimitive]
        let options: JSONDeserializer.Options
        let depth: Int
        public let structurePath: StructurePath
        var elementStructurePath: StructurePath
        var idx: Int = 0
        
        init(array: [JSONPrimitive], options: JSONDeserializer.Options, structurePath: StructurePath, depth: Int = 0) throws(DeserializationError) {
            // Check depth limit before creating container
            guard depth < JSONPrimitiveDeserializer.maximumRecursionDepth else {
                throw .dataCorrupted(message: "Too many nested arrays or dictionaries")
            }
            
            self.array = array
            self.options = options
            self.structurePath = structurePath
            self.elementStructurePath = structurePath.appending(index: -1)
            self.depth = depth + 1
        }
        
        public var capacityHint: Int? {
            array.count
        }
                
        public mutating func nextElement() throws(DeserializationError) -> JSONPrimitiveDeserializer? {
            if idx == array.endIndex { return nil }
            let value = array[idx]
            idx += 1
            self.elementStructurePath.incrementLast()
            return JSONPrimitiveDeserializer(value: value, options: options, structurePath: self.elementStructurePath, depth: self.depth)
        }
        
        public consuming func finish() throws(DeserializationError) { }
    }

    public consuming func beginStruct() throws(DeserializationError) -> StructDeserializer {
        guard case let .dictionary(elements) = value else {
            throw value.typeMismatchError(expectedTypeDescription: "dictionary", at: self.structurePath)
        }
        return try StructDeserializer(elements: elements, options: self.options, structurePath: self.structurePath, depth: self.depth)
    }
    
    public consuming func beginDictionary() throws(DeserializationError) -> DictionaryDeserializer {
        try self.beginStruct()
    }
    
    public consuming func beginArray() throws(DeserializationError) -> ArrayDeserializer {
        guard case let .array(array) = value else {
            throw value.typeMismatchError(expectedTypeDescription: "array", at: self.structurePath)
        }
        return try ArrayDeserializer(array: array, options: self.options, structurePath: self.structurePath, depth: self.depth)
    }
    
}

extension JSONPrimitiveDeserializer {
    public func deserialize(_: Bool.Type) throws(DeserializationError) -> Bool {
        guard case let .bool(bool) = value else {
            throw value.typeMismatchError(expectedTypeDescription: "Bool", at: self.structurePath)
        }
        return bool
    }
    
    public func deserialize(_ hint: Int.Type) throws(DeserializationError) -> Int {
        guard case let .number(number) = value else {
            throw value.typeMismatchError(expectedTypeDescription: "Int", at: self.structurePath)
        }
        do {
            return try number[hint]
        } catch {
            fatalError("TODO: Wrap/convert error")
        }
    }
    
    public func deserialize(_ hint: Int8.Type) throws(DeserializationError) -> Int8 {
        guard case let .number(number) = value else {
            throw value.typeMismatchError(expectedTypeDescription: "Int8", at: self.structurePath)
        }
        do {
            return try number[hint]
        } catch {
            fatalError("TODO: Wrap/convert error")
        }
    }
    
    public func deserialize(_ hint: Int16.Type) throws(DeserializationError) -> Int16 {
        guard case let .number(number) = value else {
            throw value.typeMismatchError(expectedTypeDescription: "Int16", at: self.structurePath)
        }
        do {
            return try number[hint]
        } catch {
            fatalError("TODO: Wrap/convert error")
        }
    }
    
    public func deserialize(_ hint: Int32.Type) throws(DeserializationError) -> Int32 {
        guard case let .number(number) = value else {
            throw value.typeMismatchError(expectedTypeDescription: "Int32", at: self.structurePath)
        }
        do {
            return try number[hint]
        } catch {
            fatalError("TODO: Wrap/convert error")
        }
    }
    
    public func deserialize(_ hint: Int64.Type) throws(DeserializationError) -> Int64 {
        guard case let .number(number) = value else {
            throw value.typeMismatchError(expectedTypeDescription: "Int64", at: self.structurePath)
        }
        do {
            return try number[hint]
        } catch {
            fatalError("TODO: Wrap/convert error")
        }
    }
    
    public func deserialize(_ hint: UInt.Type) throws(DeserializationError) -> UInt {
        guard case let .number(number) = value else {
            throw value.typeMismatchError(expectedTypeDescription: "UInt", at: self.structurePath)
        }
        do {
            return try number[hint]
        } catch {
            fatalError("TODO: Wrap/convert error")
        }
    }
    
    public func deserialize(_ hint: UInt8.Type) throws(DeserializationError) -> UInt8 {
        guard case let .number(number) = value else {
            throw value.typeMismatchError(expectedTypeDescription: "UInt8", at: self.structurePath)
        }
        do {
            return try number[hint]
        } catch {
            fatalError("TODO: Wrap/convert error")
        }
    }
    
    public func deserialize(_ hint: UInt16.Type) throws(DeserializationError) -> UInt16 {
        guard case let .number(number) = value else {
            throw value.typeMismatchError(expectedTypeDescription: "UInt16", at: self.structurePath)
        }
        do {
            return try number[hint]
        } catch {
            fatalError("TODO: Wrap/convert error")
        }
    }
    
    public func deserialize(_ hint: UInt32.Type) throws(DeserializationError) -> UInt32 {
        guard case let .number(number) = value else {
            throw value.typeMismatchError(expectedTypeDescription: "UInt32", at: self.structurePath)
        }
        do {
            return try number[hint]
        } catch {
            fatalError("TODO: Wrap/convert error")
        }
    }
    
    public func deserialize(_ hint: UInt64.Type) throws(DeserializationError) -> UInt64 {
        guard case let .number(number) = value else {
            throw value.typeMismatchError(expectedTypeDescription: "UInt64", at: self.structurePath)
        }
        do {
            return try number[hint]
        } catch {
            fatalError("TODO: Wrap/convert error")
        }
    }
    
    public func deserialize(_ hint: Float.Type) throws(DeserializationError) -> Float {
        guard case let .number(number) = value else {
            throw value.typeMismatchError(expectedTypeDescription: "Float", at: self.structurePath)
        }
        do {
            return try number[hint]
        } catch {
            fatalError("TODO: Wrap/convert error")
        }
    }
    
    public func deserialize(_ hint: Double.Type) throws(DeserializationError) -> Double {
        guard case let .number(number) = value else {
            throw value.typeMismatchError(expectedTypeDescription: "Double", at: self.structurePath)
        }
        do {
            return try number[hint]
        } catch {
            fatalError("TODO: Wrap/convert error")
        }
    }
    
    public func deserialize(_: String.Type) throws(DeserializationError) -> String {
        guard case let .string(string) = value else {
            throw value.typeMismatchError(expectedTypeDescription: "String", at: self.structurePath)
        }
        return string
    }
    
    @_lifetime(immortal)
    public func deserializeString<V: DeserializationStringVisitor & ~Copyable & ~Escapable>(_ visitor: borrowing V) throws(DeserializationError) -> V.DeserializedValue {
        let string = try self.deserialize(String.self)
        return try visitor.visitString(string)
    }
    
    public func deserializeNumber() throws(DeserializationError) -> JSONPrimitive.Number {
        guard case let .number(number) = value else {
            throw value.typeMismatchError(expectedTypeDescription: "number", at: self.structurePath)
        }
        return number
    }
    
    public func deserializeNil() throws(DeserializationError) -> Bool {
        return value == .null
    }
    
    public consuming func skip() throws(DeserializationError) {}
    
    @_lifetime(immortal)
    func deserializeUnhintedNumber<V: JSONDeserializationVisitor & ~Copyable & ~Escapable>(_ visitor: borrowing V, number: JSONPrimitive.Number) throws(DeserializationError) -> V.DeserializedValue {
        // Check if the visitor wants arbitrary precision numbers
        if visitor.prefersArbitraryPrecisionNumbers {
            return try visitor.visitArbitraryPrecisionNumber(number.extendedPrecisionRepresentation.utf8Span)
        }
        
        return try deserializeUnhintedNumberCommon(visitor, number: number)
    }
    
    @_lifetime(immortal)
    func deserializeUnhintedNumberCommon<V: DeserializationNumberVisitor & ~Copyable & ~Escapable>(_ visitor: borrowing V, number: JSONPrimitive.Number) throws(DeserializationError) -> V.DeserializedValue {
        do throws(_JSONDeserializationError) {
            return try number.visit(visitor)
        } catch {
            switch error {
            case .json(let error):
                throw error.at(self.structurePath)
            case .deserialization(let error):
                throw error
            }
        }
    }
    
    @_lifetime(immortal)
    public func deserializeAny<V: JSONDeserializationVisitor & ~Copyable & ~Escapable>(_ visitor: borrowing V) throws(DeserializationError) -> V.DeserializedValue {
        switch value {
        case .string(let string):
            return try visitor.visitString(string)
        case .number(let number):
            return try deserializeUnhintedNumber(visitor, number: number)
        case .null:
            return try visitor.visitNone()
        case .bool(let bool):
            return try visitor.visit(bool)
        case .dictionary(let elements):
            var deserializer = try JSONPrimitiveDeserializer.StructDeserializer(elements: elements, options: self.options, structurePath: self.structurePath, depth: self.depth)
            return try visitor.visit(deserializer: &deserializer)
        case .array(let array):
            var deserializer = try JSONPrimitiveDeserializer.ArrayDeserializer(array: array, options: self.options, structurePath: self.structurePath, depth: self.depth)
            return try visitor.visit(deserializer: &deserializer)
        }
    }
    
    public func deserializeJSONPrimitive() -> JSONPrimitive {
        self.value
    }
    
    @_transparent
    @_alwaysEmitIntoClient
    public consuming func _deserializeAsJSON<TAsJSON: JSONDeserializable & ~Copyable>(_ type: TAsJSON.Type) throws(DeserializationError) -> TAsJSON {
        try deserialize(TAsJSON.self)
    }
    
    @inline(__always)
    @_alwaysEmitIntoClient
    public consuming func deserialize<T: JSONDeserializable & CommonDeserializable & ~Copyable>(_ type: T.Type) throws(DeserializationError) -> T {
        return try self._deserializeAsJSON(type)
    }
    
    public consuming func deserialize<T: CommonDeserializable & ~Copyable>(_ type: T.Type) throws(DeserializationError) -> T {
        return try T.deserialize(from: self)
    }
    
#if !hasFeature(Embedded)
    @_disfavoredOverload
    public consuming func deserialize<T: Decodable>(_ t: T.Type) throws(DeserializationError) -> T {
        // JSONPrimitiveDeserializer already has a JSONPrimitive, so we can directly create an AdaptorDecoder
        let deserializer = AdaptorDecoder(
            value: self.value,
            decoderContext: JSONPrimitive.DecoderContext(
                userInfo: [:], // JSONPrimitiveDeserializer doesn't currently track userInfo
                options: self.options
            ),
            codingPath: self.structurePath.toCodingKeys()
        )
        
        do {
            return try T(from: deserializer)
        } catch { fatalError("TODO: Wrap/convert error" ) }
    }
#endif
}

extension JSONPrimitiveDeserializer: CommonDeserializer {
    // TODO: Default implementation?
    @_lifetime(immortal)
    public consuming func deserializeDictionary<T: ~Copyable & ~Escapable>(_ closure: (inout StructDeserializer) throws(DeserializationError) -> T) throws(DeserializationError) -> T {
        try deserializeStruct(closure)
    }
    
    // TODO: Default implementation?
    public var supportsDeserializeAny: Bool {
        true
    }
    
    @_lifetime(immortal)
    public consuming func deserializeAny<V : CommonDeserializationVisitor>(_ visitor: V) throws(DeserializationError) -> V.DeserializedValue {
        let result: V.DeserializedValue
        switch self.value {
        case .string:
            result = try self.deserializeString(visitor)
        case .dictionary:
            var dictDeserializer = try self.beginDictionary()
            result = try visitor.visit(deserializer: &dictDeserializer)
            try dictDeserializer.finish()
        case .array:
            var seqDeserializer = try self.beginArray()
            result = try visitor.visit(deserializer: &seqDeserializer)
            try seqDeserializer.finish()
        case .bool(let bool):
            result = try visitor.visit(bool)
        case .null:
            result = try visitor.visitNone()
        case .number(let number):
            result = try deserializeUnhintedNumberCommon(visitor, number: number)
        }
        return result
    }
    
    struct JSONPrimitiveArrayByteIterator: DeserializationBytesIterator {
        var iterator: [JSONPrimitive].Iterator
        var scratch = InlineArray<256, UInt8>(repeating: 0)
        let byteCountHint: Int?
        
        init(iterator: [JSONPrimitive].Iterator, count: Int) {
            self.iterator = iterator
            self.byteCountHint = count
        }
        
        @_lifetime(&self)
        mutating func nextChunk() throws(DeserializationError) -> RawSpan? {
            var count = 0
            while count < scratch.count, let byte = try self.next() {
                scratch[count] = byte
                count &+= 1
            }
            guard count > 0 else { return nil }
            return scratch.span.bytes.extracting(first: count)
        }
        
        mutating func next() throws(DeserializationError) -> UInt8? {
            guard let nextValue = iterator.next() else {
                return nil
            }
            do {
                return try nextValue.deserialize(UInt8.self)
            } catch {
                fatalError("TODO: Convert/wrap error")
            }
        }
    }
    
    
    @_lifetime(immortal)
    public consuming func deserializeBytes<V: DeserializationBytesVisitor>(_ visitor: V) throws(DeserializationError) -> V.DeserializedValue {
        do throws(_JSONDeserializationError) {
            switch self.value {
            case .string(let string):
                let content = string.utf8Span
                var iterator = Base64ChunkIterator(text: content.span)
                return try visitor.visitBytes(&iterator) ^^ .visitorError
            case .array(let array):
                var iterator = JSONPrimitiveArrayByteIterator(iterator: array.makeIterator(), count: array.count)
                let result = try visitor.visitBytes(&iterator) ^^ .visitorError
                return result
            default:
                throw .deserialization(self.value.typeMismatchError(expectedTypeDescription: "base64 string or byte array", at: self.structurePath))
            }
        } catch {
            switch error {
            case .json(let error):
                throw error.at(self.structurePath)
            case .deserialization(let error):
                throw error
            }
        }
    }
    
    public typealias DictionaryDeserializer = StructDeserializer
}

public struct JSONIntermediateKeyValueStorage {
    var storage: [(key: String, value: JSONPrimitive)] = .init()
    let options: JSONDeserializer.Options
    
    internal init(options: JSONDeserializer.Options) {
        self.options = options
    }
    
    public var isEmpty: Bool { storage.isEmpty }
    
    public mutating func append(_ pair: (key: String, value: JSONPrimitive)) {
        self.storage.append(pair)
    }
}

extension JSONPrimitive {
    @usableFromInline
    func typeMismatchError(expectedTypeDescription: String, at path: StructurePath) -> DeserializationError {
        switch self {
        case .array(let array): .typeMismatch(expected: expectedTypeDescription, found: "\(array)", at: path)
        case .dictionary(let dict): .typeMismatch(expected: expectedTypeDescription, found: "\(dict)", at: path)
        case .bool(let bool): .typeMismatch(expected: expectedTypeDescription, found: bool.description, at: path)
        case .number(let number): .typeMismatch(expected: expectedTypeDescription, found: number.extendedPrecisionRepresentation, at: path)
        case .string(let string): .typeMismatch(expected: expectedTypeDescription, found: "\"\(string)\"", at: path)
        case .null: .typeMismatch(expected: expectedTypeDescription, found: "null", at: path)
        }
    }
}
