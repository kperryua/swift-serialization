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

import SwiftSyntax
import SwiftSyntaxMacros
import SwiftDiagnostics

struct JSONSerializationExpanion: SerializationExpansion {
    let type: SerializationExpansionType
    let accessLevel: SerializationDeclarationAccessLevel

    let serializableProtocolName = "JSONSerializable"
    let deserializableProtocolName = "JSONDeserializable"
    let combinedProtocolName = "JSONSerializable, JSONDeserializable"

    let fieldTypeName = "JSONFields"
    let serializableFieldProtocolName = "JSONOptimizedSerializationField"
    let deserializableFieldProtocolName = "JSONOptimizedDeserializationField"
    let combinedFieldProtocolName = "JSONOptimizedSerializationField, JSONOptimizedDeserializationField"

    let deserializerType = "some JSONDeserializerProtocol & ~Copyable & ~Escapable"
    let structDeserializerType = "some JSONDictionaryDeserializer & ~Copyable & ~Escapable"

    let serializerType = "some JSONSerializerProtocol & ~Copyable & ~Escapable"

    func withType(_ type: SerializationExpansionType) -> Self { .init(type: type, accessLevel: accessLevel) }
}
