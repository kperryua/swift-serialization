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

// TODO: Sorting
// TODO: Pretty

public struct JSONSerializer {
    public struct Options {
        /// The strategy to use for non-JSON-conforming floating-point values (IEEE 754 infinity and NaN).
        public enum NonConformingFloatSerializationStrategy : Sendable {
            /// Throw upon encountering non-conforming values. This is the default strategy.
            case `throw`
            
            /// Serialize the values using the given representation strings.
            case convertToString(positiveInfinity: String, negativeInfinity: String, nan: String)
            
            private func _positiveInfinityOrThrow() throws(SerializationError) -> String {
                // TODO: How to add structurePath?
                switch self {
                case .throw: throw .invalidValue("infinity")
                case .convertToString(let positiveInfinity, _, _):
                    return positiveInfinity
                }
            }
            
            private func _negativeInfinityOrThrow() throws(SerializationError) -> String {
                // TODO: How to add structurePath?
                switch self {
                case .throw: throw .invalidValue("-infinity")
                case .convertToString(_, let negativeInfinity, _):
                    return negativeInfinity
                }
            }
            
            private func _nanOrThrow() throws(SerializationError) -> String {
                // TODO: How to add structurePath?
                switch self {
                case .throw: throw .invalidValue("NaN")
                case .convertToString(_, _, let nan):
                    return nan
                }
            }
            
            @inline(__always)
            internal func handleNonConformingFloat<T: BinaryFloatingPoint>(_ value: T) throws(SerializationError) -> String? {
                switch value {
                case T.infinity:
                    return try _positiveInfinityOrThrow()
                case -T.infinity:
                    return try _negativeInfinityOrThrow()
                default:
                    if value.isNaN {
                        return try _nanOrThrow()
                    }
                    return nil
                }
            }
        }
        
        var assumesTopLevelDictionary = false // TODO: Unimplemented
        internal var nonConformingFloatSerializationStrategy: NonConformingFloatSerializationStrategy
        internal var withoutEscapingSlashes: Bool
        internal var pretty: Bool
        
        // WORKAROUND: Nontrivial (existential container) field to work around
        // sil_movechecking_bug_missed_copy compiler bug.
        // Remove once the compiler bug is fixed.
        private let _compilerWorkaround: (any Sendable)? = nil
        
        public init(assumesTopLevelDictionary: Bool = false,
                    nonConformingFloatSerializationStrategy: NonConformingFloatSerializationStrategy = .throw,
                    withoutEscapingSlashes: Bool = false,
                    pretty: Bool = false
        ) {
            self.assumesTopLevelDictionary = assumesTopLevelDictionary
            self.nonConformingFloatSerializationStrategy = nonConformingFloatSerializationStrategy
            self.withoutEscapingSlashes = withoutEscapingSlashes
            self.pretty = pretty
        }
    }
    
    let options: Options
    
    public init(options: Options = .init()) {
        self.options = options
    }
    
    // TODO: Temporarily public
    
    // Inlinable for the same reason as the `CommonSerializable` overload below: `JSONSerializable`'s requirement is
    // generic over the serializer, so it has to be called with `JSONDirectSerializer` known to be specialized.
    @_disfavoredOverload
    @inlinable
    public func serialize(_ value: borrowing some JSONSerializable & ~Copyable) throws(SerializationError) -> GrowableSerializationBytes {
        try _serializeWithRootSerializer { serializer throws(SerializationError) in
            try value.serialize(to: serializer)
        }
    }
    
    // Inlinable so the client specializes the value's `serialize(to:)` for `JSONDirectSerializer`:
    // `CommonSerializable`'s requirement is generic over the serializer, and a call through the witness runs
    // its unspecialized body. The root setup stays out of line in `_serializeWithRootSerializer`.
    @_disfavoredOverload
    @inlinable
    public func serialize(_ value: borrowing some CommonSerializable & ~Copyable) throws(SerializationError) -> GrowableSerializationBytes {
        try _serializeWithRootSerializer { serializer throws(SerializationError) in
            try value.serialize(to: serializer)
        }
    }

    @usableFromInline
    internal func _serializeWithRootSerializer(_ body: (consuming JSONDirectSerializer) throws(SerializationError) -> Void) throws(SerializationError) -> GrowableSerializationBytes {
        var rootNode = JSONDirectSerializer.StructurePathNode.root
        var state = JSONDirectSerializer.State(options: self.options)
        try body(JSONDirectSerializer(stateRef: MutableRef(&state), node: MutableRef(&rootNode)))
        state.fillEmptySlot(since: 0)
        return state.takeBytes()
    }
    
    // TODO: Replace with a more desirable span-based interface
    @inlinable
    public func serialize<T: ~Copyable>(_ value: borrowing some JSONSerializable & ~Copyable, _ resultSpanClosure: (RawSpan) throws(SerializationError) -> T) throws(SerializationError) -> T {
        let bytes: GrowableSerializationBytes = try self.serialize(value)
        return try resultSpanClosure(bytes.span.bytes)
    }
    
    @inlinable
    public func serialize<T: ~Copyable>(_ value: borrowing some JSONSerializable & CommonSerializable & ~Copyable, _ resultSpanClosure: (RawSpan) throws(SerializationError) -> T) throws(SerializationError) -> T {
        @_transparent func asJSON<TAsJSON: JSONSerializable & ~Copyable>(_ value: borrowing TAsJSON) throws(SerializationError) -> T {
            try self.serialize(value, resultSpanClosure)
        }
        return try asJSON(value)
    }
    
    @inlinable
    public func serialize<T: ~Copyable>(_ value: borrowing some CommonSerializable & ~Copyable, _ resultSpanClosure: (RawSpan) throws(SerializationError) -> T) throws(SerializationError) -> T {
        let bytes: GrowableSerializationBytes = try self.serialize(value)
        return try resultSpanClosure(bytes.span.bytes)
    }
}

public struct JSONDirectSerializer: JSONSerializerProtocol, ~Copyable, ~Escapable {
    enum StructurePathNode {
        case root
        case array(Int, parent: UnsafeMutablePointer<StructurePathNode>)
        // The key is recorded as the range of its (JSON-escaped) contents in the serializer's output, not as a pointer
        // into the caller's key storage, which can be gone by the time the path is read. `keyStart` is -1 until a key
        // has been written.
        case dictionary(keyStart: Int, keyEnd: Int, parent: UnsafeMutablePointer<StructurePathNode>)
        
        @usableFromInline
        @inline(__always)
        static func newDictionaryNode(withParent parent: UnsafeMutablePointer<StructurePathNode>) -> Self {
            .dictionary(keyStart: -1, keyEnd: -1, parent: parent)
        }
        
        @usableFromInline
        @inline(__always)
        static func newArrayNode(withParent parent: UnsafeMutablePointer<StructurePathNode>) -> Self {
            .array(-1, parent: parent)
        }

        /// Records that the key just written occupies `contentStart..<contentEnd` of the output (between its quotes).
        @inline(__always)
        mutating func setDictionaryKey(contentStart: Int, contentEnd: Int) {
            guard case .dictionary(_, _, let parent) = self else {
                preconditionFailure("Wrong node type")
            }
            self = .dictionary(keyStart: contentStart, keyEnd: contentEnd, parent: parent)
        }

        @inline(__always)
        mutating func incrementArrayIndex() {
            guard case .array(let idx, let parent) = self else {
                preconditionFailure("Wrong node type")
            }
            self = .array(idx + 1, parent: parent)
        }

        func printStructurePathAddrs() {
            switch self {
            case .root:
                print("root")
            case .array(_, let parent):
                parent.pointee.printStructurePathAddrs()
                print("array: \(parent)")
            case .dictionary(_, _, let parent):
                parent.pointee.printStructurePathAddrs()
                print("dict: \(parent)")
            }
        }
        
        /// The components of the path to this node. `output` is the serializer's output so far, which holds the keys.
        func pathComponents(in output: Span<UInt8>) -> [StructurePath.Component] {
            switch self {
            case .root: return []
            case .dictionary(let keyStart, let keyEnd, let parentPtr):
                var components = parentPtr.pointee.pathComponents(in: output)
                if keyStart >= 0 {
                    // The key is JSON string contents in the output, so decode it as the deserializer decodes keys.
                    let key = output.bytes.withUnsafeBytes { bytes in
                        JSONParserDeserializer.StructurePathNode.deserializedDictionaryKey(UnsafeRawBufferPointer(rebasing: bytes[keyStart..<keyEnd]))
                    }
                    components.append(.stringKey(key))
                }
                return components
            case .array(let index, let parentPtr):
                var components = parentPtr.pointee.pathComponents(in: output)
                if index != -1 {
                    components.append(.index(index))
                }
                return components
            }
        }
        
        func path(in output: Span<UInt8>) -> StructurePath {
            .init(self.pathComponents(in: output))
        }
        
    }

    typealias Options = JSONSerializer.Options

    // A thin handle: the output state lives in the root owner and is reached through `stateRef`.
    var stateRef: MutableRef<State>
    // The path node of the innermost container this value is being written into (the root node at top level).
    // This is a typed, lifetime-checked borrow of the node, which lives in the container (or in the root's frame):
    // the compiler keeps the container from being moved, mutated or destroyed while this handle exists.
    var node: MutableRef<StructurePathNode>
    
    var state: State {
        @inline(__always) _read { yield stateRef.value }
        @inline(__always) _modify { yield &stateRef.value }
    }
    
    @_lifetime(copy stateRef, copy node)
    internal init(stateRef: consuming MutableRef<State>, node: consuming MutableRef<StructurePathNode>) {
        self.stateRef = stateRef
        self.node = node
    }
    
    /// A fresh handle to the same output state, for use while `self` is still needed afterwards.
    @inline(__always)
    @_lifetime(&self)
    internal mutating func reborrowed() -> JSONDirectSerializer {
        JSONDirectSerializer(stateRef: MutableRef(&stateRef.value), node: MutableRef(&node.value))
    }
    
    public var structurePath: StructurePath {
        state.structurePath(for: node.value)
    }

    public func printStructurePathAddrs() {
        self.node.value.printStructurePathAddrs()
    }
    
    public consuming func serializeNil() throws(SerializationError) {
        state.writer.write("null")
    }
    
    public consuming func serialize(_ bool: Bool) throws(SerializationError) {
        if bool {
            state.writer.write("true")
        } else {
            state.writer.write("false")
        }
    }
    
    public consuming func serialize(_ value: Int) throws(SerializationError) {
        value.withDecimalDescriptionSpan { self.state.writer.serializeSimpleStringContentsSpan($0) }
    }
    public consuming func serialize(_ value: Int8) throws(SerializationError) {
        value.withDecimalDescriptionSpan { self.state.writer.serializeSimpleStringContentsSpan($0) }
    }
    public consuming func serialize(_ value: Int16) throws(SerializationError) {
        value.withDecimalDescriptionSpan { self.state.writer.serializeSimpleStringContentsSpan($0) }
    }
    public consuming func serialize(_ value: Int32) throws(SerializationError) {
        value.withDecimalDescriptionSpan { self.state.writer.serializeSimpleStringContentsSpan($0) }
    }
    public consuming func serialize(_ value: Int64) throws(SerializationError) {
        value.withDecimalDescriptionSpan { self.state.writer.serializeSimpleStringContentsSpan($0) }
    }
    public consuming func serialize(_ value: Int128) throws(SerializationError) {
        value.withDecimalDescriptionSpan { self.state.writer.serializeSimpleStringContentsSpan($0) }
    }
    public consuming func serialize(_ value: UInt) throws(SerializationError) {
        value.withDecimalDescriptionSpan { self.state.writer.serializeSimpleStringContentsSpan($0) }
    }
    public consuming func serialize(_ value: UInt8) throws(SerializationError) {
        value.withDecimalDescriptionSpan { self.state.writer.serializeSimpleStringContentsSpan($0) }
    }
    public consuming func serialize(_ value: UInt16) throws(SerializationError) {
        value.withDecimalDescriptionSpan { self.state.writer.serializeSimpleStringContentsSpan($0) }
    }
    public consuming func serialize(_ value: UInt32) throws(SerializationError) {
        value.withDecimalDescriptionSpan { self.state.writer.serializeSimpleStringContentsSpan($0) }
    }
    public consuming func serialize(_ value: UInt64) throws(SerializationError) {
        value.withDecimalDescriptionSpan { self.state.writer.serializeSimpleStringContentsSpan($0) }
    }
    public consuming func serialize(_ value: UInt128) throws(SerializationError) {
        value.withDecimalDescriptionSpan { self.state.writer.serializeSimpleStringContentsSpan($0) }
    }
    
    @inline(__always)
    private consuming func serializeFloat<T: BinaryFloatingPoint & CustomStringConvertible>(_ value: T) throws(SerializationError) {
        if let string = try state.options.nonConformingFloatSerializationStrategy.handleNonConformingFloat(value) {
            self.state.writer.serializeString(string, checkForEscapes: false)
        } else {
            // Work on the UTF-8 bytes: `hasSuffix`/`removeLast` are `Character` operations that need the Unicode data tables.
            let description = value.description
            var bytes = description.utf8Span.span
            if bytes.count >= 2 {
                let tail = bytes.extracting(last: 2)
                if tail[0] == UInt8(ascii: "."), tail[1] == UInt8(ascii: "0") {
                    bytes = bytes.extracting(first: bytes.count - 2)
                }
            }
            self.state.writer.serializeSimpleStringContentsSpan(bytes)
        }
    }
    
    public consuming func serialize(_ value: Float) throws(SerializationError) {
        try serializeFloat(value)
    }

#if !((os(macOS) || targetEnvironment(macCatalyst)) && arch(x86_64)) // Float16 is unavailable on Intel Macs
    // Overrides the `Float` default so the output is the shortest `Float16` representation (0.1, not 0.099975586).
    public consuming func serialize(_ value: Float16) throws(SerializationError) {
        try serializeFloat(value)
    }
#endif
    
    public consuming func serialize(_ value: Double) throws(SerializationError) {
        try serializeFloat(value)
    }
    public consuming func serialize(arbitraryPrecisionNumber: UTF8Span) throws(SerializationError) {
        self.state.writer.serializeSimpleStringContentsSpan(arbitraryPrecisionNumber)
    }
    
    public consuming func serialize(_ string: String) throws(SerializationError) {
        state.writer.serializeString(string, checkForEscapes: true)
    }
    public consuming func serializeString(_ span: UTF8Span) throws(SerializationError) {
        state.writer.serializeStringSpan(span, checkForEscapes: true)
    }
    
    // TODO: Do we still need a "bytes serialization strategy"? TBH, this should probably be base64 by default? Would this be specified by a parameter, or globally on the serializer?
    // musli serializes bytes as an array. There's no configuration option. It probably relies on an attribute to force a base64 string.
    @_lifetime(copy self)
    public consuming func beginBytes(byteCount _: Int?) throws(SerializationError) -> BytesSerializer {
        do {
            try state.writer.prepareForArray(depth: state.depth)
        } catch {
            throw error.at(self.structurePath, serializationValueDescription: "bytes")
        }
        state.depth &+= 1
        return BytesSerializer(wrappingSerializer: self)
    }
    
    public consuming func serializeBytes(_ bytes: [UInt8]) throws(SerializationError) {
        try self.serializeBytes(bytes.span.bytes)
    }
    
    @_lifetime(copy self)
    public consuming func beginDictionary() throws(SerializationError) -> DictionarySerializer {
        do {
            try state.writer.prepareForObject(depth: state.depth)
        } catch {
            throw error.at(self.structurePath, serializationValueDescription: "dictionary")
        }
        state.depth += 1
        return DictionarySerializer(wrappingSerializer: self, closesEnumCase: false)
    }
    
    @_lifetime(copy self)
    public consuming func beginArray() throws(SerializationError) -> ArraySerializer {
        do {
            try state.writer.prepareForArray(depth: state.depth)
        } catch {
            throw error.at(self.structurePath, serializationValueDescription: "array")
        }
        state.depth += 1
        return ArraySerializer(wrappingSerializer: self)
    }
    
    // Overload for enums with no associated values.
    public consuming func serializeEnumCase(_ name: UTF8Span) throws(SerializationError) {
        do {
            try state.writer.prepareForObject(depth: state.depth)
        } catch {
            throw error.at(self.structurePath, serializationValueDescription: "enum case named \(String(copying: name))")
        }
        state.depth += 1
        state.writer.prepareForObjectKey(first: true)
        state.writer.serializeStringSpan(name, checkForEscapes: true) // TODO: Make this parameterizable.
        state.writer.prepareForObjectValue()
        do {
            try state.writer.prepareForObject(depth: state.depth)
        } catch {
            state.depth -= 1
            throw error.at(self.structurePath, serializationValueDescription: "associated values for enum case named \(String(copying: name))")
        }
        state.writer.finishObject(empty: true)
        state.depth -= 1
        state.writer.finishObject(empty: false)
    }
    
    /// Writes `{"name":{` for an enum case with associated values and increments the depth for each brace.
    private mutating func writeEnumCasePrefix(_ name: UTF8Span) throws(SerializationError) {
        do {
            try state.writer.prepareForObject(depth: state.depth)
        } catch {
            throw error.at(self.structurePath, serializationValueDescription: "enum case named \(String(copying: name))")
        }
        state.depth += 1
        state.writer.prepareForObjectKey(first: true)
        state.writer.serializeStringSpan(name, checkForEscapes: true) // TODO: Make this parameterizable.
        state.writer.prepareForObjectValue()
        
        do {
            try state.writer.prepareForObject(depth: state.depth)
        } catch {
            state.depth -= 1
            throw error.at(self.structurePath, serializationValueDescription: "associated values for enum case named \(String(copying: name))")
        }
        state.depth += 1
    }
    
    @_lifetime(copy self)
    public consuming func beginEnumCase(_ name: UTF8Span, associatedValueCount: Int) throws(SerializationError) -> StructSerializer {
        try writeEnumCasePrefix(name)
        return DictionarySerializer(wrappingSerializer: self, closesEnumCase: true)
    }
    
    @_lifetime(copy self)
    public consuming func beginEnumCase(_ field: some SerializationField, associatedValueCount: Int) throws(SerializationError) -> StructSerializer {
        try field.withUTF8Span { span throws(SerializationError) in
            try self.writeEnumCasePrefix(span)
        }
        return DictionarySerializer(wrappingSerializer: self, closesEnumCase: true)
    }
    
    @inlinable
    public consuming func serialize<Key: SerializationStringKeyRepresentable, Value: JSONSerializable>(_ dictionary: [Key:Value]) throws(SerializationError) -> Void {
        var dictSerializer = try beginDictionary()
        for (key, value) in dictionary {
            try key.withSerializationStringUTF8Span { utf8Span throws(SerializationError) in
                try dictSerializer.serialize(key: utf8Span, value: value)
            }
        }
        try dictSerializer.finish()
    }
    
    @inlinable
    public consuming func serialize<Key: SerializationStringKeyRepresentable, Value: JSONSerializable & CommonSerializable>(_ dictionary: [Key:Value]) throws(SerializationError) -> Void {
        var dictSerializer = try beginDictionary()
        for (key, value) in dictionary {
            try key.withSerializationStringUTF8Span { utf8Span throws(SerializationError) in
                try JSONDirectSerializer.serializeAsJSON(value, to: dictSerializer.valueSerializer(forKey: utf8Span))
            }
        }
        try dictSerializer.finish()
    }
}

extension JSONDirectSerializer {
    struct State: ~Copyable {
        let options: Options
        var writer: JSONWriter
        var depth: Int
        
        init(options: Options) {
            self.writer = JSONWriter(pretty: options.pretty, withoutEscapingSlashes: options.withoutEscapingSlashes)
            self.options = options
            self.depth = 0
        }
        
        /// The path to `node`. Dictionary keys are read back from the output written so far.
        func structurePath(for node: borrowing StructurePathNode) -> StructurePath {
            node.path(in: writer.data.span)
        }
        
        consuming func takeBytes() -> GrowableSerializationBytes {
            writer.data
        }
        
        /// Writes `{}` if nothing has been written since `start`: the value slot was left empty by its serializer.
        @inline(__always)
        mutating func fillEmptySlot(since start: Int) {
            guard writer.data.count == start else { return }
            if (try? writer.prepareForObject(depth: depth)) != nil {
                writer.finishObject(empty: true)
            }
        }
    }
}

extension JSONDirectSerializer {
    public struct DictionarySerializer: JSONDictionarySerializer, ~Copyable, ~Escapable {
        public typealias KeySerializer = DictionaryKeySerializer
        public typealias ValueSerializer = JSONDirectSerializer
        
        var innerSerializer: JSONDirectSerializer
        var serializedFirstKey: Bool = false
        // This dictionary's path node. Value serializers borrow it (`MutableRef`), which keeps this dictionary pinned.
        var pathNode: StructurePathNode
        // The depth inside this dictionary (the enum case wrapper's too, if any).
        let depth: Int
        // Output offset where the last value slot started, or -1. Checked lazily: an empty slot becomes `{}`.
        var pendingSlot: Int = -1
        // The dictionary holds an enum case's associated values; `finish()` also closes the `{"case":` wrapper.
        let closesEnumCase: Bool
        
        @_lifetime(copy wrappingSerializer)
        init(wrappingSerializer: consuming JSONDirectSerializer, closesEnumCase: Bool) {
            // The parent's node is reached through the handle we were created from. `innerSerializer` keeps that handle
            // (a typed `MutableRef` to the parent's node), so the compiler won't let the parent, or anything above it,
            // move, be mutated or be destroyed while this container exists. That is what makes the raw `parent` pointer
            // stored in this container's node valid for as long as this container (and anything below it) can use it.
            let parent = unsafe withUnsafeMutablePointer(to: &wrappingSerializer.node.value) { unsafe $0 }
            self.depth = wrappingSerializer.state.depth
            self.pathNode = .newDictionaryNode(withParent: parent)
            self.closesEnumCase = closesEnumCase
            self.innerSerializer = wrappingSerializer
        }
        
        /// A serializer for a value inside this dictionary. It borrows this dictionary's node and the output state.
        @inline(__always)
        @_lifetime(&self)
        mutating func childSerializer() -> JSONDirectSerializer {
            JSONDirectSerializer(stateRef: MutableRef(&innerSerializer.stateRef.value), node: MutableRef(&pathNode))
        }
        
        /// Re-establishes this dictionary's depth and settles the previous slot.
        @inline(__always)
        mutating func settle() {
            innerSerializer.state.depth = depth
            if pendingSlot >= 0 {
                innerSerializer.state.fillEmptySlot(since: pendingSlot)
                pendingSlot = -1
            }
        }
        
        @inline(__always)
        mutating func writeKey(_ key: UTF8Span, checkForEscapes: Bool) {
            settle()
            innerSerializer.state.writer.prepareForObjectKey(first: !serializedFirstKey)
            let keyQuoteOffset = innerSerializer.state.writer.data.count
            innerSerializer.state.writer.serializeStringSpan(key, checkForEscapes: checkForEscapes)
            // The key's contents are between the quotes; the path reads them back from the output.
            pathNode.setDictionaryKey(contentStart: keyQuoteOffset + 1, contentEnd: innerSerializer.state.writer.data.count - 1)
            serializedFirstKey = true
            innerSerializer.state.writer.prepareForObjectValue()
            pendingSlot = innerSerializer.state.writer.data.count
        }
        
        @_lifetime(&self)
        public mutating func keySerializer() throws(SerializationError) -> DictionaryKeySerializer {
            settle()
            innerSerializer.state.writer.prepareForObjectKey(first: !serializedFirstKey)
            serializedFirstKey = true
            return DictionaryKeySerializer(innerSerializer: childSerializer())
        }
        
        @_lifetime(&self)
        public mutating func valueSerializer() throws(SerializationError) -> JSONDirectSerializer {
            settle()
            innerSerializer.state.writer.prepareForObjectValue()
            pendingSlot = innerSerializer.state.writer.data.count
            return childSerializer()
        }
        
        @_lifetime(&self, copy key)
        public mutating func valueSerializer(forKey key: UTF8Span, checkForEscapes: Bool) throws(SerializationError) -> JSONDirectSerializer {
            writeKey(key, checkForEscapes: checkForEscapes)
            return childSerializer()
        }
        
        @inline(__always)
        @_alwaysEmitIntoClient
        @_lifetime(&self, copy key)
        public mutating func valueSerializer(forKey key: UTF8Span) throws(SerializationError) -> JSONDirectSerializer {
            try self.valueSerializer(forKey: key, checkForEscapes: true)
        }
        
        public consuming func finish() throws(SerializationError) {
            if pendingSlot >= 0 {
                innerSerializer.state.fillEmptySlot(since: pendingSlot)
            }
            innerSerializer.state.writer.finishObject(empty: !serializedFirstKey)
            if closesEnumCase {
                innerSerializer.state.writer.finishObject(empty: false)
                innerSerializer.state.depth = depth &- 2
            } else {
                innerSerializer.state.depth = depth &- 1
            }
        }
        
        @inline(__always)
        @_alwaysEmitIntoClient
        @_lifetime(self: copy self)
        public mutating func serialize(key: UTF8Span, valueSerializer: (consuming JSONDirectSerializer) throws(SerializationError) -> Void) throws(SerializationError) {
            try valueSerializer(try self.valueSerializer(forKey: key, checkForEscapes: true))
        }
        
        @inline(__always)
        @_alwaysEmitIntoClient
        @_lifetime(self: copy self)
        public mutating func serialize(key: UTF8Span, checkForEscapes: Bool, valueSerializer: (consuming JSONDirectSerializer) throws(SerializationError) -> Void) throws(SerializationError) {
            try valueSerializer(try self.valueSerializer(forKey: key, checkForEscapes: checkForEscapes))
        }
        
        public var structurePath: StructurePath {
            innerSerializer.state.structurePath(for: pathNode)
        }
    }
   
    public struct DictionaryKeySerializer: CommonSerializer, ~Copyable, ~Escapable {
        var innerSerializer: JSONDirectSerializer
        
        // TODO: Would prefer Never
        public typealias ArraySerializer = JSONDirectSerializer.ArraySerializer
        public typealias DictionarySerializer = JSONDirectSerializer.DictionarySerializer
        public typealias StructSerializer = JSONDirectSerializer.StructSerializer
        public typealias BytesSerializer = JSONDirectSerializer.BytesSerializer

        public consuming func serialize(_ string: String) throws(SerializationError) {
            let keyQuoteOffset = innerSerializer.state.writer.data.count
            try innerSerializer.reborrowed().serialize(string)
            innerSerializer.node.value.setDictionaryKey(contentStart: keyQuoteOffset + 1, contentEnd: innerSerializer.state.writer.data.count - 1)
        }
        
        public consuming func serializeString(_ span: UTF8Span) throws(SerializationError) {
            let keyQuoteOffset = innerSerializer.state.writer.data.count
            try innerSerializer.reborrowed().serializeString(span)
            innerSerializer.node.value.setDictionaryKey(contentStart: keyQuoteOffset + 1, contentEnd: innerSerializer.state.writer.data.count - 1)
        }
        
        /// Writes a number as a quoted key: JSON object keys must be strings.
        @inline(__always)
        private mutating func serializeNumberKey(_ write: (consuming JSONDirectSerializer) throws(SerializationError) -> Void) throws(SerializationError) {
            innerSerializer.state.writer.write(ascii: ._quote)
            let contentStart = innerSerializer.state.writer.data.count
            try write(innerSerializer.reborrowed())
            let contentEnd = innerSerializer.state.writer.data.count
            innerSerializer.state.writer.write(ascii: ._quote)
            innerSerializer.node.value.setDictionaryKey(contentStart: contentStart, contentEnd: contentEnd)
        }
        
        public consuming func serialize(_ value: Int) throws(SerializationError) { try serializeNumberKey { (s) throws(SerializationError) in try s.serialize(value) } }
        public consuming func serialize(_ value: Int8) throws(SerializationError) { try serializeNumberKey { (s) throws(SerializationError) in try s.serialize(value) } }
        public consuming func serialize(_ value: Int16) throws(SerializationError) { try serializeNumberKey { (s) throws(SerializationError) in try s.serialize(value) } }
        public consuming func serialize(_ value: Int32) throws(SerializationError) { try serializeNumberKey { (s) throws(SerializationError) in try s.serialize(value) } }
        public consuming func serialize(_ value: Int64) throws(SerializationError) { try serializeNumberKey { (s) throws(SerializationError) in try s.serialize(value) } }
        public consuming func serialize(_ value: Int128) throws(SerializationError) { try serializeNumberKey { (s) throws(SerializationError) in try s.serialize(value) } }
        public consuming func serialize(_ value: UInt) throws(SerializationError) { try serializeNumberKey { (s) throws(SerializationError) in try s.serialize(value) } }
        public consuming func serialize(_ value: UInt8) throws(SerializationError) { try serializeNumberKey { (s) throws(SerializationError) in try s.serialize(value) } }
        public consuming func serialize(_ value: UInt16) throws(SerializationError) { try serializeNumberKey { (s) throws(SerializationError) in try s.serialize(value) } }
        public consuming func serialize(_ value: UInt32) throws(SerializationError) { try serializeNumberKey { (s) throws(SerializationError) in try s.serialize(value) } }
        public consuming func serialize(_ value: UInt64) throws(SerializationError) { try serializeNumberKey { (s) throws(SerializationError) in try s.serialize(value) } }
        public consuming func serialize(_ value: UInt128) throws(SerializationError) { try serializeNumberKey { (s) throws(SerializationError) in try s.serialize(value) } }
        
        public var structurePath: StructurePath {
            innerSerializer.structurePath
        }
    }
   
    public typealias StructSerializer = DictionarySerializer
}

extension JSONDirectSerializer {
    public struct ArraySerializer: JSONArraySerializer, ~Copyable, ~Escapable {
        var innerSerializer: JSONDirectSerializer
        var serializedFirstValue: Bool = false
        var pathNode: StructurePathNode
        let depth: Int
        // Output offset where the last element slot started, or -1. Checked lazily: an empty slot becomes `{}`.
        var pendingSlot: Int = -1
        
        @_lifetime(copy wrappingSerializer)
        init(wrappingSerializer: consuming JSONDirectSerializer) {
            // The parent's node is reached through the handle we were created from. `innerSerializer` keeps that handle
            // (a typed `MutableRef` to the parent's node), so the compiler won't let the parent, or anything above it,
            // move, be mutated or be destroyed while this container exists. That is what makes the raw `parent` pointer
            // stored in this container's node valid for as long as this container (and anything below it) can use it.
            let parent = unsafe withUnsafeMutablePointer(to: &wrappingSerializer.node.value) { unsafe $0 }
            self.depth = wrappingSerializer.state.depth
            self.pathNode = .newArrayNode(withParent: parent)
            self.innerSerializer = wrappingSerializer
        }
        
        @_lifetime(&self)
        public mutating func elementSerializer() throws(SerializationError) -> JSONDirectSerializer {
            innerSerializer.state.depth = depth
            if pendingSlot >= 0 {
                innerSerializer.state.fillEmptySlot(since: pendingSlot)
            }
            innerSerializer.state.writer.prepareForArrayElement(first: !serializedFirstValue)
            serializedFirstValue = true
            pathNode.incrementArrayIndex()
            pendingSlot = innerSerializer.state.writer.data.count
            return JSONDirectSerializer(stateRef: MutableRef(&innerSerializer.stateRef.value), node: MutableRef(&pathNode))
        }
        
        public consuming func finish() throws(SerializationError) {
            if pendingSlot >= 0 {
                innerSerializer.state.fillEmptySlot(since: pendingSlot)
            }
            innerSerializer.state.writer.finishArray(empty: !serializedFirstValue)
            innerSerializer.state.depth = depth &- 1
        }

        public var structurePath: StructurePath {
            innerSerializer.state.structurePath(for: pathNode)
        }
    }
}

extension JSONDirectSerializer {
    /// Writes bytes as an array of integers.
    public struct BytesSerializer: CommonBytesSerializer, ~Copyable, ~Escapable {
        var innerSerializer: JSONDirectSerializer
        var first = true
        
        @_lifetime(copy wrappingSerializer)
        init(wrappingSerializer: consuming JSONDirectSerializer) {
            self.innerSerializer = wrappingSerializer
        }
        
        public mutating func serialize(_ byte: UInt8) throws(SerializationError) {
            innerSerializer.state.writer.prepareForArrayElement(first: first)
            first = false
            byte.withDecimalDescriptionSpan { innerSerializer.state.writer.serializeSimpleStringContentsSpan($0) }
        }
        
        public mutating func serialize(_ bytes: RawSpan) throws(SerializationError) {
            bytes.withUnsafeBytes { buffer in
                for byte in buffer {
                    innerSerializer.state.writer.prepareForArrayElement(first: first)
                    first = false
                    byte.withDecimalDescriptionSpan { innerSerializer.state.writer.serializeSimpleStringContentsSpan($0) }
                }
            }
        }
        
        public consuming func finish() throws(SerializationError) {
            innerSerializer.state.depth &-= 1
            innerSerializer.state.writer.finishArray(empty: first)
        }
    }
}

extension JSONDirectSerializer {
    @_lifetime(copy self)
    public consuming func beginStruct(fieldCount _: Int?) throws(SerializationError) -> StructSerializer {
        try self.beginDictionary()
    }
    
    @_lifetime(copy self)
    public consuming func beginDictionary(pairCount _: Int?) throws(SerializationError) -> DictionarySerializer {
        try self.beginDictionary()
    }
    
    @_lifetime(copy self)
    public consuming func beginArray(elementCount _: Int?) throws(SerializationError) -> ArraySerializer {
        try self.beginArray()
    }
}

// MARK: - Convenience Extensions for Context-based Serialization

extension JSONDirectSerializer {
    /// Convenience: serialize a JSONSerializable value using its default implementation.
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
    
    @inline(__always)
    @_alwaysEmitIntoClient
    public consuming func serialize<T: CommonSerializable>(_ value: borrowing T) throws(SerializationError) {
        try value.serialize(to: self)
    }
}

#if !hasFeature(Embedded)
// MARK: - Convenience Extension for Encodable support

extension JSONDirectSerializer {
    @_disfavoredOverload
    public consuming func serialize<T: Encodable>(_ value: T) throws(SerializationError) {
        do {
            let serializer = AdaptorEncoder<JSONPrimitive>(encoderContext: .init(userInfo: [:], options: state.options), codingPath: self.structurePath.toCodingKeys())
            try serializer.encode(value)
            let encodedValue = serializer.encodedValue
            try encodedValue.serialize(to: self)
        } catch {
            fatalError("TODO: Wrap/translate error")
        }
    }
}
#endif
