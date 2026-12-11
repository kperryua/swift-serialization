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

// Deserializing the string at the reader's position as pieces instead of building a `String`.
//
// A JSON string with escapes is made of runs of text that are verbatim in the input, and the results of deserializing
// the escape sequences between them. Each of those is valid UTF-8 on its own: runs end at an ASCII backslash or quote,
// which never occur inside a multi-byte sequence, and an escape deserializes to whole scalars (a surrogate pair written
// as two `\u` escapes is deserialized as one). So pieces never split a scalar and can be concatenated without
// revalidation.

extension JSONParserDeserializer.ParserState.DocumentReader {
    /// How the content of a string begins.
    enum StringStart: ~Escapable {
        /// The content has no escapes, so it is a slice of the input. The closing quote has been consumed.
        case verbatim(UTF8Span)
        /// The content has an escape. The reader is at the first backslash, and the content began at `start`.
        case escaped(start: Int)
    }

    /// Scans the content of the string that begins at the reader's position, just after the opening quote.
    @_lifetime(copy self)
    mutating func beginString() throws(_JSONDeserializationError) -> StringStart {
        let start = readOffset
        let byte = try skipUTF8StringTillQuoteOrBackslashOrInvalidCharacter() ^^ .jsonError
        guard _fastPath(byte & 0xe0 != 0) else {
            throw .json(.unescapedControlCharacterInString(ascii: byte, location: .countingLinesAndColumns(upTo: readOffset, in: bytes)))
        }
        guard byte == ._quote else {
            return .escaped(start: start)
        }
        let content = try verbatimRun(start ..< readOffset) ^^ .jsonError
        moveReaderIndex(forwardBy: 1) // consume the closing quote
        return .verbatim(content)
    }

    /// The bytes in `range` as a `UTF8Span`, validated unless the whole input has been validated already.
    @_lifetime(copy self)
    func verbatimRun(_ range: Range<Int>) throws(JSONError) -> UTF8Span {
        let subspan = bytes.extracting(unchecked: range)
        if utf8Validated {
            return UTF8Span(unchecked: .init(_bytes: subspan), isKnownASCII: false)
        }
        do {
            return try UTF8Span(validating: .init(_bytes: subspan))
        } catch {
            throw .cannotConvertInputStringDataToUTF8(location: .countingLinesAndColumns(upTo: range.lowerBound, in: bytes))
        }
    }
}

extension JSONParserDeserializer {
    /// The pieces of a string that contains escapes: the verbatim runs of text around the escapes, and the deserialized
    /// results of each group of consecutive escapes.
    struct StringPieceIterator: DeserializationUTF8Iterator, ~Copyable, ~Escapable {
        var state: ParserState

        /// The deserialized result of the escapes most recently parsed.
        private var scratch = UniqueArray<UInt8>(minimumCapacity: 8)
        /// Consecutive escapes are combined into one piece until it reaches this many bytes, and the next escape starts
        /// a new piece. An escape is deserialized whole, so a piece can end up to three bytes longer than this.
        private static var escapedPieceLengthLimit: Int { 64 }
        /// The verbatim run that precedes the first escape, if there is one, still to be returned.
        private var pendingRun: Range<Int>?
        /// Whether the reader is at a backslash that has not been consumed yet.
        private var atBackslash = true
        private var finished = false

        /// `state` must be at the first backslash of a string whose content began at `start`.
        @_lifetime(copy incomingState)
        init(state incomingState: consuming ParserState, start: Int) {
            state = incomingState
            let firstEscape = state.reader.readOffset
            pendingRun = firstEscape > start ? start ..< firstEscape : nil
        }

        @_lifetime(&self)
        mutating func nextPiece() throws(JSONError) -> UTF8Span? {
            if let run = pendingRun {
                pendingRun = nil
                return try state.reader.verbatimRun(run)
            }
            while !finished {
                if atBackslash {
                    // Deserialize consecutive escapes into the scratch buffer, so that they are one piece. Each escape
                    // adds whole scalars, so the piece never splits one. The limit keeps the buffer small when a
                    // string is mostly escapes; the rest of them make up the next piece.
                    scratch.removeAll()
                    repeat {
                        state.reader.moveReaderIndex(forwardBy: 1) // consume the backslash
                        try state.reader._parseEscapeSequence(into: &scratch)
                    } while scratch.count < Self.escapedPieceLengthLimit && state.reader.peek() == ._backslash
                    atBackslash = state.reader.peek() == ._backslash
                    return UTF8Span(unchecked: scratch.span, isKnownASCII: false)
                }
                let runStart = state.reader.readOffset
                let byte = try state.reader.skipUTF8StringTillQuoteOrBackslashOrInvalidCharacter()
                guard _fastPath(byte & 0xe0 != 0) else {
                    throw .unescapedControlCharacterInString(ascii: byte, location: .countingLinesAndColumns(upTo: state.reader.readOffset, in: state.reader.bytes))
                }
                let runEnd = state.reader.readOffset
                if byte == ._quote {
                    state.reader.moveReaderIndex(forwardBy: 1) // consume the closing quote
                    finished = true
                } else {
                    atBackslash = true
                }
                if runEnd > runStart {
                    return try state.reader.verbatimRun(runStart ..< runEnd)
                }
            }
            return nil
        }

        @_lifetime(&self)
        mutating func nextChunk() throws(DeserializationError) -> UTF8Span? {
            do throws(JSONError) {
                return try nextPiece()
            } catch {
                throw error.at(state.structurePath)
            }
        }

        /// Consumes whatever the visitor left unread, so the reader ends up after the closing quote.
        @_lifetime(self: copy self)
        mutating func finish() throws(JSONError) {
            while !finished || pendingRun != nil {
                guard try nextPiece() != nil else { break }
            }
        }
    }
}
