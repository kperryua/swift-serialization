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
#if canImport(stdlib_h)
import stdlib_h // With xlocale, brings in strtod_l and strtof_l.
import xlocale
#endif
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

public struct JSONDeserializer {
    @usableFromInline
    internal var options: Options
    
    public struct Options {
        /// The strategy to use for non-JSON-conforming floating-point values (IEEE 754 infinity and NaN).
        public enum NonConformingFloatDeserializationStrategy : Sendable {
            /// Throw upon encountering non-conforming values. This is the default strategy.
            case `throw`
            
            /// Deserialize the values using the given representation strings.
            case convertFromString(positiveInfinity: String, negativeInfinity: String, nan: String)
        }
        
        var assumesTopLevelDictionary = false // TODO: Unimplemented
        internal var nonConformingFloatDeserializationStrategy: NonConformingFloatDeserializationStrategy
        
        public init(assumesTopLevelDictionary: Bool = false,
                    nonConformingFloatDeserializationStrategy: NonConformingFloatDeserializationStrategy = .throw) {
            self.assumesTopLevelDictionary = assumesTopLevelDictionary
            self.nonConformingFloatDeserializationStrategy = nonConformingFloatDeserializationStrategy
        }
    }
    
    public init(options: Options = .init()) {
        self.options = options
    }
    
    // TODO: RawSpan-taking functions need to detect Unicode serialization (including BOM) and convert to UTF-8, if necessary.
    @usableFromInline
    internal func _deserialize<T: JSONDeserializable & ~Copyable>(_ type: T.Type, from bytes: RawSpan, closure: (consuming JSONParserDeserializer) throws(DeserializationError) -> T) throws(DeserializationError) -> T {
        var node = JSONParserDeserializer.StructurePathNode.root
        return try withUnsafeMutablePointer(to: &node) { ptr throws(DeserializationError) in
            let localOptions = self.options
            var progress = JSONParserDeserializer.ParserProgress(readOffset: 0, depth: 0, currentTopStructurePathNode: ptr, utf8Validated: false, options: localOptions)
            var parserState = JSONParserDeserializer.ParserState(unvalidatedUTF8Span: bytes, progress: MutableRef(&progress))

            let result = try closure(JSONParserDeserializer(state: parserState.reborrowed()))

            try parserState._finishDeserialize()

            return result
        }
    }
    
    @inlinable
    public func deserialize<T: JSONDeserializable & ~Copyable>(_ type: T.Type, from bytes: RawSpan) throws(DeserializationError) -> T {
        try _deserialize(type, from: bytes) { inner throws(DeserializationError) in
            try inner.deserialize(type)
        }
    }

    @usableFromInline
    internal func _deserialize<T: CommonDeserializable>(_ type: T.Type, from bytes: RawSpan, closure: (consuming JSONParserDeserializer) throws(DeserializationError) -> T) throws(DeserializationError) -> T {
        var node = JSONParserDeserializer.StructurePathNode.root
        return try withUnsafeMutablePointer(to: &node) { ptr throws(DeserializationError) in
            let localOptions = self.options
            var progress = JSONParserDeserializer.ParserProgress(readOffset: 0, depth: 0, currentTopStructurePathNode: ptr, utf8Validated: false, options: localOptions)
            var parserState = JSONParserDeserializer.ParserState(unvalidatedUTF8Span: bytes, progress: MutableRef(&progress))

            let result = try closure(JSONParserDeserializer(state: parserState.reborrowed()))

            try parserState._finishDeserialize()

            return result
        }
    }

    @_disfavoredOverload
    @inlinable
    public func deserialize<T: CommonDeserializable>(_ type: T.Type, from bytes: RawSpan) throws(DeserializationError) -> T {
        try _deserialize(type, from: bytes) { parserDeserializer throws(DeserializationError) in
            try parserDeserializer.deserialize(type)
        }
    }
    
    @usableFromInline
    internal func _deserialize<T: JSONDeserializable & ~Copyable>(_ type: T.Type, from utf8: UTF8Span, closure: (consuming JSONParserDeserializer) throws(DeserializationError) -> T) throws(DeserializationError) -> T {
        var node = JSONParserDeserializer.StructurePathNode.root
        return try withUnsafeMutablePointer(to: &node) { ptr throws(DeserializationError) in
            let localOptions = self.options
            var progress = JSONParserDeserializer.ParserProgress(readOffset: 0, depth: 0, currentTopStructurePathNode: ptr, utf8Validated: true, options: localOptions)
            var parserState = JSONParserDeserializer.ParserState(utf8: utf8, progress: MutableRef(&progress))

            let result = try closure(JSONParserDeserializer(state: parserState.reborrowed()))

            try parserState._finishDeserialize()

            return result
        }
    }
    
    @inlinable
    public func deserialize<T: JSONDeserializable & ~Copyable>(_ type: T.Type, from utf8: UTF8Span) throws(DeserializationError) -> T {
        try _deserialize(type, from: utf8) { inner throws(DeserializationError) in
            try inner.deserialize(type)
        }
    }

    @usableFromInline
    internal func _deserialize<T: CommonDeserializable>(_ type: T.Type, from utf8: UTF8Span, closure: (consuming JSONParserDeserializer) throws(DeserializationError) -> T) throws(DeserializationError) -> T {
        var node = JSONParserDeserializer.StructurePathNode.root
        return try withUnsafeMutablePointer(to: &node) { ptr throws(DeserializationError) in
            let localOptions = self.options
            var progress = JSONParserDeserializer.ParserProgress(readOffset: 0, depth: 0, currentTopStructurePathNode: ptr, utf8Validated: true, options: localOptions)
            var parserState = JSONParserDeserializer.ParserState(utf8: utf8, progress: MutableRef(&progress))

            let result = try closure(JSONParserDeserializer(state: parserState.reborrowed()))

            try parserState._finishDeserialize()

            return result
        }
    }

    @_disfavoredOverload
    @inlinable
    public func deserialize<T: CommonDeserializable>(_ type: T.Type, from utf8: UTF8Span) throws(DeserializationError) -> T {
        try _deserialize(type, from: utf8) { parserDeserializer throws(DeserializationError) in
            try parserDeserializer.deserialize(type)
        }
    }
}

// strtod and strtof follow the process's C locale, whose decimal separator may not be ".", so parse in the "C" locale,
// as swift-foundation's Platform.strtod_clocale does. OpenBSD has no strtod_l.
#if canImport(ucrt)
nonisolated(unsafe) private let _cLocale = _create_locale(LC_ALL, "C")
#elseif !canImport(Darwin) && !os(OpenBSD)
// glibc and wasi-libc declare strtod_l only under _GNU_SOURCE, which Package.swift defines for this target on Linux and WASI.
nonisolated(unsafe) private let _cLocale = newlocale(LC_NUMERIC_MASK, "C", nil)!
#endif

#if os(FreeBSD)
// FreeBSD declares strtod_l and strtof_l only in <xlocale.h>, which Swift's Glibc module doesn't include, but libc exports them.
// The locale_t is passed as a raw pointer.
@_extern(c, "strtod_l")
private func _c_strtod_l(_ str: UnsafeRawPointer, _ end: UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>?, _ locale: UnsafeMutableRawPointer?) -> Double
@_extern(c, "strtof_l")
private func _c_strtof_l(_ str: UnsafeRawPointer, _ end: UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>?, _ locale: UnsafeMutableRawPointer?) -> Float
#endif

@inline(__always)
func _strtodCLocale(_ str: UnsafeRawPointer, _ end: inout UnsafeMutablePointer<CChar>?) -> Double {
#if canImport(Darwin)
    strtod_l(str, &end, nil) // nil is the "C" locale.
#elseif canImport(ucrt)
    _strtod_l(str, &end, _cLocale)
#elseif os(OpenBSD)
    strtod(str, &end)
#elseif os(FreeBSD)
    _c_strtod_l(str, &end, UnsafeMutableRawPointer(_cLocale))
#else
    strtod_l(str, &end, _cLocale)
#endif
}

@inline(__always)
func _strtofCLocale(_ str: UnsafeRawPointer, _ end: inout UnsafeMutablePointer<CChar>?) -> Float {
#if canImport(Darwin)
    strtof_l(str, &end, nil)
#elseif canImport(ucrt)
    _strtof_l(str, &end, _cLocale)
#elseif os(OpenBSD)
    strtof(str, &end)
#elseif os(FreeBSD)
    _c_strtof_l(str, &end, UnsafeMutableRawPointer(_cLocale))
#else
    strtof_l(str, &end, _cLocale)
#endif
}

@usableFromInline
protocol PrevalidatedJSONNumberBufferConvertible {
    init?(prevalidatedBuffer buffer: borrowing RawSpan)
}

extension Double : PrevalidatedJSONNumberBufferConvertible {
    @usableFromInline
    init?(prevalidatedBuffer buffer: borrowing RawSpan) {
        let deserializedValue = buffer.withUnsafeBytes { buff -> Double? in
            // TODO: Trying to diagnose why floating point parsing is failing w
//            if let str = String._tryFromUTF8(buff.bindMemory(to: UInt8.self)) {
//                print("Parsing: \(str) from baseAddress \(buff.baseAddress!)")
//            }
            
            var endPtr: UnsafeMutablePointer<CChar>? = nil
            let deserializedValue = _strtodCLocale(buff.baseAddress!, &endPtr)
            if let endPtr {
                if buff.baseAddress!.advanced(by: buff.count) == endPtr {
                    return deserializedValue
                }
//                else {
//                    print("Got value: \(deserializedValue) but failing prevalidatedBuffer because of bad pointer. Expected \(buff.baseAddress!.advanced(by: buff.count)) vs \(endPtr)")
//                }
                return nil
            } else {
                return nil
            }
        }
        guard let deserializedValue else { return nil }
        self = deserializedValue
    }
}

extension Float : PrevalidatedJSONNumberBufferConvertible {
    @usableFromInline
    init?(prevalidatedBuffer buffer: RawSpan) {
        let deserializedValue = buffer.withUnsafeBytes { buff -> Float? in
            var endPtr: UnsafeMutablePointer<CChar>? = nil
            let deserializedValue = _strtofCLocale(buff.baseAddress!, &endPtr)
            if let endPtr, buff.baseAddress!.advanced(by: buff.count) == endPtr {
                return deserializedValue
            } else {
                return nil
            }
        }
        guard let deserializedValue else { return nil }
        self = deserializedValue
    }
}
