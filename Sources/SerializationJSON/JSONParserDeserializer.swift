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

#if canImport(Darwin)
import Darwin
#elseif canImport(Bionic)
import Bionic
#elseif canImport(Glibc)
import Glibc
#elseif canImport(Musl)
import Musl
#elseif canImport(ucrt)
import ucrt
#elseif canImport(WASILibc)
import WASILibc
#endif

// TODO: EMBEDDED: Don't use the `final class` Internals type for Embedded only. We shouldn't have the same typed-throws overhead there anyway.

public struct JSONParserDeserializer: JSONDeserializerProtocol, ~Copyable, ~Escapable {
    @usableFromInline
    internal typealias Options = JSONDeserializer.Options
    
    // Structures with container nesting deeper than this limit are not valid.
    @usableFromInline
    internal static var maximumRecursionDepth: Int { 512 }
    
    // `state` is a copy of the owner's input view. All copies share one `ParserProgress`, so a consumed deserializer leaves the reader where it stopped.
    @usableFromInline
    internal var state: ParserState
    
    @usableFromInline
    internal var midContainer: Bool
        
    @usableFromInline
    @_lifetime(copy state)
    init(state: consuming ParserState, midContainer: Bool = false) {
        self.state = state
        self.midContainer = midContainer
    }
    
    public var structurePath: StructurePath {
        state.currentTopStructurePathNode.pointee.path
    }
    
    @_lifetime(copy self)
    public consuming func _asJSONParserDeserializer() -> JSONParserDeserializer { self }
    
    public typealias StructDeserializer = DictionaryDeserializer
    
    public struct DictionaryDeserializer: JSONDictionaryDeserializer, ~Copyable, ~Escapable {
        public typealias FieldDeserializer = JSONParserDeserializer.FieldDeserializer
        // TODO: Not right. Needs to limit to strings!
        public typealias KeyDeserializer = JSONParserDeserializer
        public typealias ValueDeserializer = JSONParserDeserializer
        
        public var capacityHint: Int? { nil }
        
        @usableFromInline
        var parserState: ParserState
        
        // This object's path node lives in the deserializer. `makeCurrentStructurePathNode()` records it as the innermost one while fields are deserialized.
        var pathNode: StructurePathNode
        let parentNode: UnsafeMutablePointer<StructurePathNode>
        let isMidContainer: Bool
        
        /// What the last call handed out and the container still has to move past.
        enum Pending: ~Escapable {
            case nothing
            /// A key was read, but not its value.
            case key(RawSpan)
            /// A key deserializer was handed out; `offset` is where it started.
            case keyDeserializer(offset: Int)
            /// A value deserializer was handed out; `offset` is where it started.
            case value(offset: Int)
        }
        var pending = Pending.nothing
                
        @usableFromInline
        @_lifetime(copy parserState)
        init(parserState: consuming ParserState, midContainer: Bool) throws(JSONError) {
            self.parentNode = parserState.currentTopStructurePathNode
            self.pathNode = .newDictionaryNode(withParent: parserState.currentTopStructurePathNode)
            self.isMidContainer = midContainer
            self.parserState = parserState
            // Only check depth and increment when creating a new container
            if !midContainer {
                // Check depth limit before creating container
                guard self.parserState.depth < JSONParserDeserializer.maximumRecursionDepth else {
                    throw JSONError.tooManyNestedArraysOrDictionaries()
                }
                
                self.parserState.depth += 1
                
                let brace = try self.parserState.reader.consumeWhitespaceAndPeek()
                try self.parserState.reader.expectBeginningOfObject(brace)
                self.parserState.reader.moveReaderIndex(forwardBy: 1) // consume open brace
            }
        }
        
        public var structurePath: StructurePath {
            pathNode.path
        }
        
        public func prepareIntermediateValueStorage() -> JSONIntermediateKeyValueStorage {
            .init(options: self.parserState.options)
        }
        
        /// Records this container's path node as the innermost one in the shared `ParserProgress`.
        ///
        /// Errors and child containers read that node to find where they are. A container is a value that can move, so
        /// its `pathNode` has no fixed address, and every call that can produce either one has to record it first.
        @inline(__always)
        mutating func makeCurrentStructurePathNode() {
            parserState.currentTopStructurePathNode = withUnsafeMutablePointer(to: &pathNode) { $0 }
        }
        
        @inline(__always)
        func liftError(_ error: _JSONDeserializationError) -> DeserializationError {
            switch error {
            case .json(let error): error.at(pathNode.path)
            case .deserialization(let error): error
            }
        }
        
        /// Moves past the previous field's value and its separator, leaving the reader at the next key or the closing brace.
        @usableFromInline
        internal mutating func settleAfterPreviousField() throws(_JSONDeserializationError) {
            switch pending {
            case .nothing:
                return
            case .key, .keyDeserializer:
                if case .keyDeserializer(let offset) = pending, parserState.reader.readOffset == offset {
                    try parserState.skipValue() ^^ .deserializationError // The key deserializer deserialized nothing.
                }
                let colon = try parserState.reader.consumeWhitespaceAndPeek() ^^ .jsonError
                try parserState.reader.expectObjectKeyValueColon(colon) ^^ .jsonError
                parserState.reader.moveReaderIndex(forwardBy: 1) // consume colon
                try parserState.skipValue() ^^ .deserializationError
            case .value(let offset):
                if parserState.reader.readOffset == offset {
                    try parserState.skipValue() ^^ .deserializationError // The value deserializer deserialized nothing.
                }
            }
            pending = .nothing
            let next = try parserState.reader.consumeWhitespaceAndPeek() ^^ .jsonError
            switch next {
            case ._comma:
                parserState.reader.moveReaderIndex(forwardBy: 1) // consume comma (which *could* be a trailing comma)
                _ = try parserState.reader.consumeWhitespaceAndPeek() ^^ .jsonError
            case ._closebrace:
                break // Wait for `finish`
            default:
                throw .json(JSONError.unexpectedCharacter(context: "in object", ascii: next, location: parserState.reader.sourceLocation))
            }
        }
        
        @_lifetime(&self)
        public mutating func expectField(required: Bool, matchingClosure: (UTF8Span) -> Bool, optimizedSafeStringKey: JSONSafeStringKey?) throws(DeserializationError) -> JSONParserDeserializer? {
            makeCurrentStructurePathNode()
            do throws(_JSONDeserializationError) {
                try settleAfterPreviousField()
                // The dictionary could be empty.
                let nextChar = try parserState.reader.consumeWhitespaceAndPeek() ^^ .jsonError
                if nextChar == ._closebrace {
                    return nil
                }
                
                _ = try parserState.reader.expectBeginningOfObjectKey(nextChar) ^^ .jsonError
                
                let savedPosition = parserState.reader.readOffset
                parserState.reader.moveReaderIndex(forwardBy: 1) // consume open quote
                let matches: Bool
                if let key = optimizedSafeStringKey {
                    matches = try parserState.reader.matchExpectedString(key.string) ^^ .jsonError
                } else {
                    let parsed = try parserState.reader.parsedStringContentAndTrailingQuote()
                    switch parsed {
                    case .span(let span):
                        matches = matchingClosure(span)
                    case .string(let str, _):
                        matches = matchingClosure(str.utf8Span)
                    }
                }
                
                guard matches, parserState.reader.read() == ._quote else {
                    parserState.reader.readOffset = savedPosition
                    return nil
                }
                
                let sourceKeyBytes: UnsafeRawBufferPointer = parserState.reader.bytes.extracting(unchecked: savedPosition+1..<parserState.reader.readOffset-1).unsafeBuffer
                
                let colon = try parserState.reader.consumeWhitespaceAndPeek() ^^ .jsonError
                try parserState.reader.expectObjectKeyValueColon(colon) ^^ .jsonError
                parserState.reader.moveReaderIndex(forwardBy: 1) // consume colon
                
                pathNode.setDictionaryKey(sourceKeyBytes)
                pending = .value(offset: parserState.reader.readOffset)
                return JSONParserDeserializer(state: parserState.reborrowed())
            } catch {
                throw liftError(error)
            }
        }
        
        @_lifetime(self: copy self)
        @_lifetime(copy self)
        public mutating func nextField() throws(DeserializationError) -> FieldDeserializer? {
            makeCurrentStructurePathNode()
            do throws(_JSONDeserializationError) {
                try settleAfterPreviousField()
                let nextChar = try parserState.reader.consumeWhitespaceAndPeek() ^^ .jsonError
                if nextChar == ._closebrace {
                    return nil
                }
                guard nextChar == ._quote else {
                    throw .json(JSONError.unexpectedCharacter(context: "at beginning of object key", ascii: nextChar, location: parserState.reader.sourceLocation))
                }
                parserState.reader.moveReaderIndex(forwardBy: 1) // consume open quote
                let key = try parserState.reader.parsedStringContentAndTrailingQuote()
                pending = .key(key.bytes)
                return FieldDeserializer(string: key)
            } catch {
                throw liftError(error)
            }
        }
        
        @_lifetime(self: copy self)
        public mutating func nextKey() throws(DeserializationError) -> String? {
            makeCurrentStructurePathNode()
            do throws(_JSONDeserializationError) {
                try settleAfterPreviousField()
                let nextChar = try parserState.reader.consumeWhitespaceAndPeek() ^^ .jsonError
                if nextChar == ._closebrace {
                    return nil
                }
                guard nextChar == ._quote else {
                    throw .json(JSONError.unexpectedCharacter(context: "at beginning of object key", ascii: nextChar, location: parserState.reader.sourceLocation))
                }
                parserState.reader.moveReaderIndex(forwardBy: 1) // consume open quote
                var key = ""
                let keySpan = try parserState.reader.parseStringContentAndTrailingQuote(&key) ^^ .jsonError
                pending = .key(keySpan)
                return key
            } catch {
                throw liftError(error)
            }
        }
        
        @_lifetime(&self)
        public mutating func nextKeyDeserializer() throws(DeserializationError) -> JSONParserDeserializer? {
            makeCurrentStructurePathNode()
            do throws(_JSONDeserializationError) {
                try settleAfterPreviousField()
                let nextChar = try parserState.reader.consumeWhitespaceAndPeek() ^^ .jsonError
                if nextChar == ._closebrace {
                    return nil
                }
                // Object keys are strings. Reject anything else here, as `nextKey()` does,
                // rather than hand the key deserializer a value it can't deserialize.
                guard nextChar == ._quote else {
                    throw .json(JSONError.unexpectedCharacter(context: "at beginning of object key", ascii: nextChar, location: parserState.reader.sourceLocation))
                }
                pending = .keyDeserializer(offset: parserState.reader.readOffset)
                return JSONParserDeserializer(state: parserState.reborrowed())
            } catch {
                throw liftError(error)
            }
        }
        
        @_lifetime(&self)
        public mutating func nextValue() throws(DeserializationError) -> JSONParserDeserializer {
            makeCurrentStructurePathNode()
            do throws(_JSONDeserializationError) {
                switch pending {
                case .keyDeserializer(let offset):
                    if parserState.reader.readOffset == offset {
                        try parserState.skipValue() ^^ .deserializationError // The key deserializer deserialized nothing.
                    }
                    let colon = try parserState.reader.consumeWhitespaceAndPeek() ^^ .jsonError
                    guard colon == ._colon else {
                        throw .json(JSONError.unexpectedCharacter(context: "in object", ascii: colon, location: parserState.reader.sourceLocation))
                    }
                    parserState.reader.moveReaderIndex(forwardBy: 1) // consume colon
                case .key(let keyBytes):
                    let colon = try parserState.reader.consumeWhitespaceAndPeek() ^^ .jsonError
                    try parserState.reader.expectObjectKeyValueColon(colon) ^^ .jsonError
                    parserState.reader.moveReaderIndex(forwardBy: 1) // consume colon
                    pathNode.setDictionaryKey(keyBytes.unsafeBuffer)
                case .nothing, .value:
                    preconditionFailure("nextValue() must follow nextField(), nextKey() or nextKeyDeserializer()")
                }
                pending = .value(offset: parserState.reader.readOffset)
                return JSONParserDeserializer(state: parserState.reborrowed())
            } catch {
                throw liftError(error)
            }
        }
        
        @_lifetime(&self)
        public mutating func remainingFieldsDeserializer() throws(DeserializationError) -> JSONParserDeserializer {
            makeCurrentStructurePathNode()
            do throws(_JSONDeserializationError) {
                try settleAfterPreviousField()
                return JSONParserDeserializer(state: parserState.reborrowed(), midContainer: true)
            } catch {
                throw liftError(error)
            }
        }
        
        public consuming func finish() throws(DeserializationError) {
            if isMidContainer {
                // The object itself is finished by whoever started it.
                makeCurrentStructurePathNode()
                do throws(_JSONDeserializationError) {
                    try settleAfterPreviousField()
                } catch {
                    throw liftError(error)
                }
            } else {
                while let _ = try self.nextField() { }
                parserState.reader.moveReaderIndex(forwardBy: 1) // consume close brace
                parserState.depth -= 1
            }
            parserState.currentTopStructurePathNode = parentNode
        }        
        /// `finish()` for callers that throw `_JSONDeserializationError`. `^^` can't do this: it can't consume `self` inside its
        /// autoclosure.
        @inline(__always)
        consuming func finishAndLiftError() throws(_JSONDeserializationError) {
            do throws(DeserializationError) { try self.finish() } catch { throw .deserialization(error) }
        }
    }
    
    public struct FieldDeserializer: JSONFieldDeserializer, ~Escapable {
        @usableFromInline
        let string: ParserState.DocumentReader.ParsedString
        
        @_lifetime(copy string)
        init(string: ParserState.DocumentReader.ParsedString) {
            self.string = string
        }
        
        @_alwaysEmitIntoClient
        @inlinable
        public func deserialize<T: DeserializationField>(_: T.Type) throws(DeserializationError) -> T {
            switch string {
            case .span(let span):
                return try T.field(for: span)
            case .string(let string, _):
                return try T.field(for: string)
            }
        }
        
        @_alwaysEmitIntoClient
        public func matches(_ field: some DeserializationField) -> Bool {
            switch string {
            case .span(let span):
                field.matches(span)
            case .string(let string, _):
                field.matches(string)
            }
        }
    }
    
    public struct ArrayDeserializer: JSONArrayDeserializer, ~Copyable, ~Escapable {
        public typealias ElementDeserializer = JSONParserDeserializer
        
        @usableFromInline var parserState: ParserState
        var hasNext: Bool
        
        // This array's path node lives in the deserializer. It is recorded as the innermost path node while elements are deserialized.
        var pathNode: StructurePathNode
        let parentNode: UnsafeMutablePointer<StructurePathNode>
        var elementPending = false
        var preElementOffset = 0
        
        @_lifetime(copy parserState)
        init(parserState: consuming ParserState, midContainer: Bool) throws(JSONError) {
            self.parentNode = parserState.currentTopStructurePathNode
            self.pathNode = .newArrayNode(withParent: parserState.currentTopStructurePathNode)
            self.parserState = parserState
            
            if !midContainer {
                // Check depth limit before creating container
                guard self.parserState.depth < JSONParserDeserializer.maximumRecursionDepth else {
                    throw JSONError.tooManyNestedArraysOrDictionaries()
                }
                
                self.parserState.depth += 1
                try self.parserState.parseArrayBeginning()
            }
            hasNext = try self.parserState.prepareForArrayElement(first: true, consumingCloseBracket: false)
        }
        
        public var structurePath: StructurePath {
            pathNode.path
        }
        
        @_lifetime(&self)
        public mutating func nextElement() throws(DeserializationError) -> JSONParserDeserializer? {
            // Record this array's node as the innermost one. `self` isn't moved while an element is in use.
            parserState.currentTopStructurePathNode = withUnsafeMutablePointer(to: &pathNode) { $0 }
            do throws(_JSONDeserializationError) {
                if elementPending {
                    elementPending = false
                    if parserState.reader.readOffset == preElementOffset {
                        try parserState.skipValue() ^^ .deserializationError // The element deserializer deserialized nothing.
                    }
                    hasNext = try parserState.prepareForArrayElement(first: false, consumingCloseBracket: false) ^^ .jsonError
                }
                guard hasNext else { return nil }
                pathNode.incrementArrayIndex()
                elementPending = true
                preElementOffset = parserState.reader.readOffset
                return JSONParserDeserializer(state: parserState.reborrowed())
            } catch {
                switch error {
                case .json(let error): throw error.at(pathNode.path)
                case .deserialization(let error): throw error
                }
            }
        }
        
        public consuming func finish() throws(DeserializationError) {
            while let _ = try self.nextElement() { }
            parserState.finishArray()
            parserState.currentTopStructurePathNode = parentNode
        }
        
        /// `finish()` for callers that throw `_JSONDeserializationError`. `^^` can't do this: it can't consume `self` inside its
        /// autoclosure.
        @inline(__always)
        consuming func finishAndLiftError() throws(_JSONDeserializationError) {
            do throws(DeserializationError) { try self.finish() } catch { throw .deserialization(error) }
        }
    }
    
    @_lifetime(copy self)
    public consuming func beginStruct() throws(DeserializationError) -> StructDeserializer {
        let pathNode = state.currentTopStructurePathNode
        do throws(JSONError) {
            return try StructDeserializer(parserState: self.state, midContainer: self.midContainer)
        } catch {
            throw error.at(pathNode.pointee.path)
        }
    }
    
    @_lifetime(copy self)
    public consuming func beginDictionary() throws(DeserializationError) -> DictionaryDeserializer {
        try self.beginStruct()
    }
    
    @_lifetime(copy self)
    public consuming func beginArray() throws(DeserializationError) -> ArrayDeserializer {
        let pathNode = state.currentTopStructurePathNode
        do throws(JSONError) {
            return try ArrayDeserializer(parserState: self.state, midContainer: self.midContainer)
        } catch {
            throw error.at(pathNode.pointee.path)
        }
    }
    
    
    @usableFromInline
    @_lifetime(self: copy self)
    internal mutating func parseDictionaryBeginning() throws(JSONError) {
        let byte = try state.reader.consumeWhitespaceAndPeek()
        try state.reader.expectBeginningOfObject(byte)
        state.reader.moveReaderIndex(forwardBy: 1) // Consume open brace.
    }
    
    @usableFromInline
    @_lifetime(self: copy self)
    internal mutating func prepareForDictKey(first: Bool) throws(JSONError) -> Bool {
        let byte = try state.reader.consumeWhitespaceAndPeek()
        switch (first, byte) {
        case (_, ._closebrace):
            state.reader.moveReaderIndex(forwardBy: 1) // Consume close brace.
            return false
        case (false, ._comma):
            state.reader.moveReaderIndex(forwardBy: 1) // Consume comma.
            let nextChar = try state.reader.consumeWhitespaceAndPeek()
            if try state.reader.expectBeginningOfObjectKey(nextChar, orEndOfObjectAfterTrailingQuote: true) == false {
                state.reader.moveReaderIndex(forwardBy: 1) // Consume close brace.
                return false
            }
            fallthrough // to quote
        case (true, ._quote):
            state.reader.moveReaderIndex(forwardBy: 1) // Consume quote.
            return true
        default:
            throw .unexpectedCharacter(context: "in object", ascii: byte, location: state.reader.sourceLocation)
        }
    }
    
    @usableFromInline
    @_lifetime(self: copy self)
    internal mutating func prepareForDictValue() throws(JSONError) {
        let colon = try state.reader.consumeWhitespaceAndPeek()
        try state.reader.expectObjectKeyValueColon(colon)
        state.reader.moveReaderIndex(forwardBy: 1) // consume colon
    }
    
}

extension JSONParserDeserializer.ParserState {
    @usableFromInline
    @_lifetime(self: copy self)
    internal mutating func parseArrayBeginning() throws(JSONError) {
        let byte = try reader.consumeWhitespaceAndPeek()
        try reader.expectBeginningOfArray(byte)
        reader.moveReaderIndex(forwardBy: 1) // Consume open bracket.
    }
    
    @usableFromInline
    @_lifetime(self: copy self)
    internal mutating func prepareForArrayElement(first: Bool, consumingCloseBracket: Bool = true) throws(JSONError) -> Bool {
        let byte = try reader.consumeWhitespaceAndPeek()
        switch (first, byte) {
        case (_, ._closebracket):
            if consumingCloseBracket {
                reader.moveReaderIndex(forwardBy: 1) // Consume close bracket
            }
            return false
        case (false, ._comma):
            reader.moveReaderIndex(forwardBy: 1) // Consume comma
            if try reader.consumeWhitespaceAndPeek() == ._closebracket {
                if consumingCloseBracket {
                    reader.moveReaderIndex(forwardBy: 1) // Consume close bracket
                }
                return false
            }
            return true
        case (true, _):
            return true
        default:
            throw .unexpectedCharacter(context: "in array", ascii: byte, location: reader.sourceLocation)
        }
    }
    
    @_lifetime(self: copy self)
    internal mutating func finishArray() {
        assert(reader.peek() == ._closebracket)
        reader.moveReaderIndex(forwardBy: 1) // Consume close bracket
        depth -= 1
    }
    
    @_lifetime(self: copy self)
    internal mutating func _finishDeserialize() throws(DeserializationError) {
        do throws(JSONError) {
            if let nonWhitespace = try reader.consumeWhitespaceAndPeek(allowingEOF: true) {
                throw JSONError.unexpectedCharacter(context: "after top-level values", ascii: nonWhitespace, location: reader.sourceLocation)
            }
        } catch {
            throw error.at(.init([]))
        }
    }
}

extension JSONParserDeserializer {
    
    public consuming func deserialize(_: Bool.Type) throws(DeserializationError) -> Bool {
        do throws(_JSONDeserializationError) {
            let byte = try state.reader.consumeWhitespaceAndPeek() ^^ .jsonError
            switch byte {
            case UInt8(ascii: "f"), UInt8(ascii: "t"):
                return try state.reader.readBool() ^^ .jsonError
            default:
                throw .deserialization(state.deserializationError(expectedTypeDescription: "boolean"))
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
    
    public consuming func deserialize(_ hint: Int.Type) throws(DeserializationError) -> Int {
        do {
            try state.reader.consumeWhitespaceAndPeek()
        } catch {
            throw error.at(self.structurePath)
        }
        return try state.deserialize(hint)
    }
    
    public consuming func deserialize(_ hint: Int8.Type) throws(DeserializationError) -> Int8 {
        do {
            try state.reader.consumeWhitespaceAndPeek()
        } catch {
            throw error.at(self.structurePath)
        }
        return try state.deserialize(hint)
    }
    
    public consuming func deserialize(_ hint: Int16.Type) throws(DeserializationError) -> Int16 {
        do {
            try state.reader.consumeWhitespaceAndPeek()
        } catch {
            throw error.at(self.structurePath)
        }
        return try state.deserialize(hint)
    }
    
    public consuming func deserialize(_ hint: Int32.Type) throws(DeserializationError) -> Int32 {
        do {
            try state.reader.consumeWhitespaceAndPeek()
        } catch {
            throw error.at(self.structurePath)
        }
        return try state.deserialize(hint)
    }
    
    public consuming func deserialize(_ hint: Int64.Type) throws(DeserializationError) -> Int64 {
        do {
            try state.reader.consumeWhitespaceAndPeek()
        } catch {
            throw error.at(self.structurePath)
        }
        return try state.deserialize(hint)
    }
    
    public consuming func deserialize(_ hint: Int128.Type) throws(DeserializationError) -> Int128 {
        do {
            try state.reader.consumeWhitespaceAndPeek()
        } catch {
            throw error.at(self.structurePath)
        }
        return try state.deserialize(hint)
    }
    
    
    public consuming func deserialize(_ hint: UInt.Type) throws(DeserializationError) -> UInt {
        do {
            try state.reader.consumeWhitespaceAndPeek()
        } catch {
            throw error.at(self.structurePath)
        }
        return try state.deserialize(hint)
    }
    
    public consuming func deserialize(_ hint: UInt8.Type) throws(DeserializationError) -> UInt8 {
        do {
            try state.reader.consumeWhitespaceAndPeek()
        } catch {
            throw error.at(self.structurePath)
        }
        return try state.deserialize(hint)
    }
    
    public consuming func deserialize(_ hint: UInt16.Type) throws(DeserializationError) -> UInt16 {
        do {
            try state.reader.consumeWhitespaceAndPeek()
        } catch {
            throw error.at(self.structurePath)
        }
        return try state.deserialize(hint)
    }
    
    public consuming func deserialize(_ hint: UInt32.Type) throws(DeserializationError) -> UInt32 {
        do {
            try state.reader.consumeWhitespaceAndPeek()
        } catch {
            throw error.at(self.structurePath)
        }
        return try state.deserialize(hint)
    }
    
    public consuming func deserialize(_ hint: UInt64.Type) throws(DeserializationError) -> UInt64 {
        do {
            try state.reader.consumeWhitespaceAndPeek()
        } catch {
            throw error.at(self.structurePath)
        }
        return try state.deserialize(hint)
    }

    public consuming func deserialize(_ hint: UInt128.Type) throws(DeserializationError) -> UInt128 {
        do {
            try state.reader.consumeWhitespaceAndPeek()
        } catch {
            throw error.at(self.structurePath)
        }
        return try state.deserialize(hint)
    }
    
    public consuming func deserialize(_ hint: Float.Type) throws(DeserializationError) -> Float {
        do throws(_JSONDeserializationError) {
            _ = try state.reader.consumeWhitespaceAndPeek() ^^ .jsonError
            return try state.deserialize(hint) ^^ .deserializationError
        } catch {
            switch error {
            case .json(let error):
                throw error.at(self.structurePath)
            case .deserialization(let error):
                throw error
            }
        }
    }
    
    public consuming func deserialize(_ hint: Double.Type) throws(DeserializationError) -> Double {
        do throws(_JSONDeserializationError) {
            _ = try state.reader.consumeWhitespaceAndPeek() ^^ .jsonError
            return try state.deserialize(hint) ^^ .deserializationError
        } catch {
            switch error {
            case .json(let error):
                throw error.at(self.structurePath)
            case .deserialization(let error):
                throw error
            }
        }
    }
    
    public consuming func deserialize(_: String.Type) throws(DeserializationError) -> String {
        do throws(_JSONDeserializationError) {
            let byte = try state.reader.consumeWhitespaceAndPeek() ^^ .jsonError
            switch byte {
            case ._quote:
                state.reader.moveReaderIndex(forwardBy: 1) // consume start quote.
                var key = ""
                _ = try state.reader.parseStringContentAndTrailingQuote(&key) ^^ .jsonError
                return key
            default:
                throw .deserialization(state.deserializationError(expectedTypeDescription: "string"))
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
    
    @_lifetime(copy self)
    public consuming func deserializeString<V: DeserializationStringVisitor & ~Copyable & ~Escapable>(_ visitor: borrowing V) throws(DeserializationError) -> V.DeserializedValue {
        do throws(_JSONDeserializationError) {
            let byte = try state.reader.consumeWhitespaceAndPeek() ^^ .jsonError
            switch byte {
            case ._quote:
                state.reader.moveReaderIndex(forwardBy: 1) // consume start quote.
                switch try state.reader.beginString() {
                case .verbatim(let span):
                    // The span is part of the deserialization input. This is explicit instead of `^^` so that the compiler
                    // checks how the result may depend on `span`; `.visitorError` asserts that it does not.
                    do throws(DeserializationError) { return try visitor.visitBorrowedUTF8Bytes(span) } catch { throw .deserialization(error) }
                case .escaped(let start):
                    // The text is not contiguous in the input, so the visitor gets it in pieces, and deserialization
                    // each escape only happens as the visitor asks for the next piece.
                    var pieces = StringPieceIterator(state: state.reborrowed(), start: start)
                    let result = try visitor.visitUTF8Bytes(&pieces) ^^ .visitorError
                    try pieces.finish() ^^ .jsonError
                    return result
                }
            default:
                throw .deserialization(state.deserializationError(expectedTypeDescription: "string"))
            }
        } catch {
            switch error {
            case .json(let error):
                throw error.at(self.structurePath)
            case .deserialization(let error):
                throw error.settingStructurePathIfAbsent(self.structurePath)
            }
        }
    }
    
    public consuming func deserializeNumber() throws(DeserializationError) -> JSONPrimitive.Number {
        do throws(_JSONDeserializationError) {
            switch try state.reader.consumeWhitespaceAndPeek() ^^ .jsonError {
            case UInt8(ascii: "-"), _asciiNumbers:
                break
            default:
                throw .deserialization(state.deserializationError(expectedTypeDescription: "number"))
            }
            let start = state.reader.readOffset
            let (_, _) = state.reader.skipNumber()
            let end = state.reader.readOffset
            guard end > start else {
                throw .deserialization(state.deserializationError(expectedTypeDescription: "number"))
            }
            let span = state.reader.bytes.extracting(unchecked: start..<end)
            let utf8Span = UTF8Span(unchecked: .init(_bytes: span), isKnownASCII: true)
            return .init(extendedPrecisionRepresentation: String(copying: utf8Span))
        } catch {
            switch error {
            case .json(let error):
                throw error.at(self.structurePath)
            case .deserialization(let error):
                throw error.settingStructurePathIfAbsent(self.structurePath)
            }
        }
    }
    
    @_lifetime(self: copy self)
    public mutating func deserializeNil() throws(DeserializationError) -> Bool {
        do {
            let byte = try state.reader.consumeWhitespaceAndPeek()
            switch byte {
            case UInt8(ascii: "n"):
                return try state.reader.matchExpectedString("null")
            default:
                return false
            }
        } catch {
            throw error.at(self.structurePath)
        }
    }
    
    public consuming func skip() throws(DeserializationError) {
        try state.skipValue()
    }
    
    @inline(__always)
    static func deserializationError(from error: _JSONDeserializationError, at pathNode: UnsafeMutablePointer<StructurePathNode>) -> DeserializationError {
        switch error {
        case .json(let error): error.at(pathNode.pointee.path)
        case .deserialization(let error): error
        }
    }
    
    @_lifetime(copy self)
    public consuming func deserializeAny<V: JSONDeserializationVisitor & ~Copyable & ~Escapable>(_ visitor: borrowing V) throws(DeserializationError) -> V.DeserializedValue {
        // TODO: Add serialization path
        let pathNode = state.currentTopStructurePathNode
        let byte: UInt8
        do throws(_JSONDeserializationError) {
            byte = try state.reader.consumeWhitespaceAndPeek() ^^ .jsonError
        } catch {
            throw Self.deserializationError(from: error, at: pathNode)
        }
        // Structured a little oddly for the benefit of error ergonomics.
        switch byte {
        case ._quote:
            return try self.deserializeString(visitor)
        case ._openbrace:
            var dictDeserializer = try self.beginDictionary()
            let result = try visitor.visit(deserializer: &dictDeserializer)
            try dictDeserializer.finish()
            return result
        case ._openbracket:
            var seqDeserializer = try self.beginArray()
            let result = try visitor.visit(deserializer: &seqDeserializer)
            try seqDeserializer.finish()
            return result
        default:
            break
        }
        do throws(_JSONDeserializationError) {
            switch byte {
            case UInt8(ascii: "f"), UInt8(ascii: "t"):
                let bool = try state.reader.readBool() ^^ .jsonError
                return try visitor.visit(bool) ^^ .visitorError
            case UInt8(ascii: "n"):
                try state.reader.readNull() ^^ .jsonError
                return try visitor.visitNone() ^^ .visitorError
            case UInt8(ascii: "-"):
                return try state.deserializeUnhintedNumber(visitor, isNegative: true) ^^ .visitorError
            case _asciiNumbers:
                return try state.deserializeUnhintedNumber(visitor, isNegative: false) ^^ .visitorError
            case ._space, ._return, ._newline, ._tab:
                fatalError("Expected that all white space is consumed")
            default:
                throw .json(JSONError.unexpectedCharacter(ascii: byte, location: state.reader.sourceLocation))
            }
        } catch {
            throw Self.deserializationError(from: error, at: pathNode)
        }
    }
    
    public consuming func deserializeJSONPrimitive() throws(DeserializationError) -> JSONPrimitive {
        return try deserializeAny(JSONElementVisitor())
    }
    
#if !hasFeature(Embedded)
    @_disfavoredOverload
    public consuming func deserialize<T: Decodable>(_ t: T.Type) throws(DeserializationError) -> T {
        let options = self.state.options
        let structurePath = self.structurePath.toCodingKeys()
        
        // First deserialize into a JSONPrimitive
        let jsonValue = try self.deserializeJSONPrimitive()
        
        // Create an AdaptorDecoder with the JSONPrimitive
        let deserializer = AdaptorDecoder(
            value: jsonValue,
            decoderContext: JSONPrimitive.DecoderContext(
                userInfo: [:], // JSONParserDeserializer doesn't currently track userInfo
                options: options
            ),
            codingPath: structurePath
        )
        
        do {
            return try T(from: deserializer)
        } catch {
            fatalError("TODO: Convert/wrap error")
        }
    }
#endif
}

extension JSONParserDeserializer {
    private struct JSONElementVisitor: JSONDeserializationVisitor {
        typealias DeserializedValue = JSONPrimitive

        func visit(deserializer: inout some JSONArrayDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> JSONPrimitive {
            var array = [JSONPrimitive]()
            while let elementDeserializer = try deserializer.nextElement() {
                array.append(try elementDeserializer.deserializeJSONPrimitive())
            }
            return .array(array)
        }
        
        func visit(deserializer: inout some JSONDictionaryDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> JSONPrimitive {
            var elements = [(key: String, value: JSONPrimitive)]()
            while let key = try deserializer.nextKey() {
                elements.append((key: key, value: try deserializer.nextValue().deserializeJSONPrimitive()))
            }
            return .dictionary(elements)
        }
        
        var prefersArbitraryPrecisionNumbers: Bool { true }
        
        func visitArbitraryPrecisionNumber(_ span: UTF8Span) throws(DeserializationError) -> JSONPrimitive {
            .number(.init(extendedPrecisionRepresentation: String(copying: span)))
        }
        
        func visitArbitraryPrecisionNumber(_ string: String) throws(DeserializationError) -> JSONPrimitive {
            .number(.init(extendedPrecisionRepresentation: string))
        }
        
        func visitNone() throws(DeserializationError) -> JSONPrimitive {
            .null
        }
        
        func visit(_ bool: Bool) throws(DeserializationError) -> JSONPrimitive {
            .bool(bool)
        }
        
        func visitUTF8Bytes(_ buffer: UTF8Span) throws(DeserializationError) -> DeserializedValue {
            return .string(String(copying: buffer))
        }
        
        func visitString(_ string: String) throws(DeserializationError) -> DeserializedValue {
            .string(string)
        }
    }
}

// StructurePathNode

extension UnsafeMutablePointer<JSONParserDeserializer.StructurePathNode> {
    @usableFromInline
    mutating func unwindToParent() {
        switch self.pointee {
        case .root: fatalError("Can't unwind serialization path past root")
        case .array(_, parent: let ptr): self = ptr
        case .dictionary(_, parent: let ptr): self = ptr
        }
    }
}

extension JSONParserDeserializer {
    // Note: This is a distinct type from JSONParserSerializer.StructurePathNode, because we track dictionary strings as, eventually, RawSpans instead of Strings (ideally) or UTF8Spans. The interpretation of the bytes is also different.
    @usableFromInline
    enum StructurePathNode {
        case root
        case array(Int, parent: UnsafeMutablePointer<StructurePathNode>)
        // TODO: If/when we can make StructurePathNode: ~Escapable, I believe we can have `.dictionary` contain a `String` instead of a UTF8Span, which will avoid the cost of BOTH retain/release AND `.utf8Span`.
        case dictionary(UnsafeRawBufferPointer, parent: UnsafeMutablePointer<StructurePathNode>)
        // We could consider a "simpleDictionaryKey" case that tracks our knowledge of whether the string had escapes or not. However optimizing the CPU time of constructing the serialization path is not paramount right now.
        
        @usableFromInline
        @inline(__always)
        static func newDictionaryNode(withParent parent: UnsafeMutablePointer<StructurePathNode>) -> Self {
            .dictionary(UnsafeRawBufferPointer(_empty: ()), parent: parent)
        }
        
        @usableFromInline
        @inline(__always)
        static func newArrayNode(withParent parent: UnsafeMutablePointer<StructurePathNode>) -> Self {
            .array(-1, parent: parent)
        }
        
        @inline(__always)
        mutating func setDictionaryKey(_ key: UnsafeRawBufferPointer) {
            guard case .dictionary(_, let parent) = self else {
                preconditionFailure("Wrong node type")
            }
            self = .dictionary(key, parent: parent)
        }
        
        @usableFromInline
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
            case .dictionary(_, let parent):
                parent.pointee.printStructurePathAddrs()
                print("dict: \(parent)")
            }
        }
        
        var pathComponents: [StructurePath.Component] {
            switch self {
            case .root: return []
            case .dictionary(let buffer, let parentPtr):
                var components = parentPtr.pointee.pathComponents
                if buffer.baseAddress != nil {
                    components.append(.stringKey(Self.deserializedDictionaryKey(buffer)))
                }
                return components
            case .array(let index, let parentPtr):
                var components = parentPtr.pointee.pathComponents
                if index != -1 {
                    components.append(.index(index))
                }
                return components
            }
        }

        static func deserializedDictionaryKey(_ buffer: UnsafeRawBufferPointer) -> String {
            guard buffer.contains(._backslash) else {
                return String(decoding: buffer, as: UTF8.self)
            }

            // The stored contents exclude the closing quote required by the string parser.
            var source = UniqueArray<UInt8>()
            source.append(copying: buffer)
            source.append(._quote)
            let deserialized = ParserState.DocumentReader.withStandalone(bytes: source.span.bytes) { (reader: inout ParserState.DocumentReader) -> String? in
                do {
                    let parsed = try reader.parsedStringContentAndTrailingQuote()
                    if reader.isEOF, case .string(let key, _) = parsed {
                        return key
                    }
                } catch {
                    // Optimized field matching can bypass validation. Preserve its raw diagnostic key on failure.
                }
                return nil
            }
            return deserialized ?? String(decoding: buffer, as: UTF8.self)
        }
        
        var path: StructurePath {
            .init(self.pathComponents)
        }
    }
}

// CommonSerializable

extension JSONParserDeserializer: CommonDeserializer {
    @_transparent
    @_alwaysEmitIntoClient
    public consuming func _deserializeAsJSON<TAsJSON: JSONDeserializable & ~Copyable>(_ type: TAsJSON.Type) throws(DeserializationError) -> TAsJSON {
        try deserialize(TAsJSON.self)
    }
    
    /// Convenience: deserialize a JSONDeserializable & CommonDeserializable type using the JSONDeserializable implementation.
    @inline(__always)
    @_alwaysEmitIntoClient
    public consuming func deserialize<T: JSONDeserializable & CommonDeserializable & ~Copyable>(_ type: T.Type) throws(DeserializationError) -> T {
        return try self._deserializeAsJSON(type)
    }
    
    @inline(__always)
    @_alwaysEmitIntoClient
    public consuming func deserialize<T: CommonDeserializable>(_ t: T.Type) throws(DeserializationError) -> T where T: Copyable {
        try T.deserialize(from: self)
    }
    
    internal
    struct JSONBytesArrayIterator: DeserializationBytesIterator, ~Copyable, ~Escapable {
        var state: ParserState
        var first = true
        var foundCloseBracket = false
        var scratch = InlineArray<256, UInt8>(repeating: 0)

        @_lifetime(copy incomingState)
        init(state incomingState: consuming ParserState) {
            state = incomingState
        }
        
        @_lifetime(self: copy self)
        mutating func finish() throws(JSONError) {
            do {
                // TODO: Meh? This check presumes that the client has already processed all the bytes. What is the right thing to do if they don't.
                while !foundCloseBracket {
                    _ = try self.next()
                }
                state.reader.moveReaderIndex(forwardBy: 1) // Consume close bracket.
            } catch {
                fatalError("TODO: Error types are confusing here")
            }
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

        @_lifetime(self: copy self)
        mutating func next() throws(DeserializationError) -> UInt8? {
            do {
                guard !foundCloseBracket else { return nil }
                
                switch try state.reader.consumeWhitespaceAndPeek() {
                case ._closebracket:
                    foundCloseBracket = true
                    return nil
                case ._comma where first == false:
                    state.reader.moveReaderIndex(forwardBy: 1) // Consume comma.
                    if try state.reader.consumeWhitespaceAndPeek() == ._closebracket {
                        foundCloseBracket = true
                        return nil
                    }
                default:
                    break
                }
            } catch {
                throw error.at(state.structurePath)
            }
            defer {
                first = false
            }
            return try state.deserialize(UInt8.self)
        }
    }
    
    @_lifetime(copy self)
    public consuming func deserializeBytes<V: DeserializationBytesVisitor>(_ visitor: V) throws(DeserializationError) -> V.DeserializedValue {
        // TODO: Add structurePath to visitor errors.
        do throws(_JSONDeserializationError) {
            // TODO: Respect data deserialization options?
            let byte = try state.reader.consumeWhitespaceAndPeek() ^^ .jsonError
            switch byte {
            case ._quote:
                state.reader.moveReaderIndex(forwardBy: 1) // consume quote
                switch try state.reader.parsedStringContentAndTrailingQuote() {
                case .span(let content):
                    var iterator = Base64ChunkIterator(text: content.span)
                    return try visitor.visitBytes(&iterator) ^^ .visitorError
                case .string(let string, _): // The string contained escapes (JSONEncoder escapes `/`).
                    let content = string.utf8Span
                    var iterator = Base64ChunkIterator(text: content.span)
                    return try visitor.visitBytes(&iterator) ^^ .visitorError
                }
            case ._openbracket:
                state.reader.moveReaderIndex(forwardBy: 1) // consume open bracket
                var iterator = JSONBytesArrayIterator(state: state.reborrowed())
                let result = try visitor.visitBytes(&iterator) ^^ .visitorError
                try iterator.finish() ^^ .jsonError
                return result
            default:
                throw .deserialization(state.deserializationError(expectedTypeDescription: "base64 string or integer array"))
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
    
    public var supportsDeserializeAny: Bool {
        true
    }
    
    @_lifetime(copy self)
    public consuming func deserializeAny<V: CommonDeserializationVisitor>(_ visitor: V) throws(DeserializationError) -> V.DeserializedValue {
        let pathNode = state.currentTopStructurePathNode
        let byte: UInt8
        do throws(_JSONDeserializationError) {
            byte = try state.reader.consumeWhitespaceAndPeek() ^^ .jsonError
        } catch {
            throw Self.deserializationError(from: error, at: pathNode)
        }
        // Structured a little oddly for the benefit of error ergonomics.
        switch byte {
        case ._quote:
            return try self.deserializeString(visitor)
        case ._openbrace:
            var dictDeserializer = try self.beginDictionary()
            let result = try visitor.visit(deserializer: &dictDeserializer)
            try dictDeserializer.finish()
            return result
        case ._openbracket:
            var seqDeserializer = try self.beginArray()
            let result = try visitor.visit(deserializer: &seqDeserializer)
            try seqDeserializer.finish()
            return result
        default:
            break
        }
        do throws(_JSONDeserializationError) {
            switch byte {
            case UInt8(ascii: "f"), UInt8(ascii: "t"):
                let bool = try state.reader.readBool() ^^ .jsonError
                return try visitor.visit(bool) ^^ .visitorError
            case UInt8(ascii: "n"):
                try state.reader.readNull() ^^ .jsonError
                return try visitor.visitNone() ^^ .visitorError
            case UInt8(ascii: "-"):
                return try state.deserializeUnhintedNumberCommon(visitor, isNegative: true) ^^ .visitorError
            case _asciiNumbers:
                return try state.deserializeUnhintedNumberCommon(visitor, isNegative: false) ^^ .visitorError
            case ._space, ._return, ._newline, ._tab:
                fatalError("Expected that all white space is consumed")
            default:
                throw .json(JSONError.unexpectedCharacter(ascii: byte, location: state.reader.sourceLocation))
            }
        } catch {
            throw Self.deserializationError(from: error, at: pathNode)
        }
    }
    
    public consuming func deserializePrimitive() throws(DeserializationError) -> JSONPrimitive {
        try self.deserializeJSONPrimitive()
    }
}

extension JSONParserDeserializer.FieldDeserializer: CommonFieldDeserializer {
    
}

#if !((os(macOS) || targetEnvironment(macCatalyst)) && arch(x86_64)) // Float16 is unavailable on Intel Macs
extension JSONParserDeserializer {
    // The generic default would build the serialization path before deserialization. Here it is only built if the value is out of range.
    public consuming func deserialize(_ type: Float16.Type) throws(DeserializationError) -> Float16 {
        let pathNode = state.currentTopStructurePathNode
        let float = try self.deserialize(Float.self)
        guard let result = Float16(deserialization: float) else {
            throw Float16.notRepresentableError(float, at: pathNode.pointee.path)
        }
        return result
    }
}
#endif
