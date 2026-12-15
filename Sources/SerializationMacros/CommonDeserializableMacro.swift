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
import SwiftSyntaxBuilder
import SwiftDiagnostics

public struct CommonDeserializableMacro { }

extension CommonDeserializableMacro: ExtensionMacro {
    public static func expansion(
        of node: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingExtensionsOf type: some TypeSyntaxProtocol,
        conformingTo protocols: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [ExtensionDeclSyntax] {
        guard let typeDecl = SerializationTypeDeclaration(
            attachedTo: declaration,
            for: node,
            providingExtensionsOf: type,
            in: context) else {
            return []
        }
        
        let expansion = CommonSerializationExpansion(type: .deserializationOnly, accessLevel: accessLevel(of: declaration))
        let peers = detectPeerMacros(node: node, declaration: declaration, expansion: expansion)
        let fields = typeDecl.makeFieldsExtension(expansion: expansion, peers: peers)
        let impl = typeDecl.makeDeserializableExtension(expansion: expansion, peers: peers, in: context)
        return fields + impl
    }
}
