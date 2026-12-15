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

// MARK: - Shared Data Types

/// Represents a detailed stored property with type information and default values
struct DetailedStoredProperty {
    let name: String
    let key: String
    let aliases: [String]
    let typeName: String
    let isOptional: Bool
    let defaultExpr: String?

    let serializationStrategy: PropertySerializationStrategy?
    let deserializationStrategy: PropertySerializationStrategy?

    var isRequired: Bool {
        !isOptional && defaultExpr == nil
    }
}

struct PropertySerializationStrategy {
    let strategy: String
}

/// Represents an associated value of an enum case
struct EnumCaseAssociatedValue {
    /// The original label from the enum case declaration, or `nil` for unlabeled parameters.
    let label: String?
    /// The label if present, or the positional name (_0, _1, etc.)
    let serializedName: String
    let typeName: String
}

/// Represents a parsed enum case with its associated values
struct EnumCaseInfo {
    let name: String
    let key: String
    let aliases: [String]
    let associatedValues: [EnumCaseAssociatedValue]
    
    var hasAssociatedValues: Bool { !associatedValues.isEmpty }
}

enum SerializationExpansionType {
    case serializationOnly
    case deserializationOnly
    case both
    
    /// Whether the generated field enum should include key lookup functionality
    var requiresSerializationFieldLookup: Bool {
        switch self {
        case .serializationOnly: false
        default: true
        }
    }

    /// Whether the generated field enum should include an "unknown" case by default
    var defaultSerializationFieldIncludesUnknownCase: Bool {
        switch self {
        case .serializationOnly: false
        default: true
        }
    }
}

/// Represents the kind of serialization fields to generate
protocol SerializationExpansion: Equatable {

    /// Describes which set of protocol(s) we're expanding.
    var type: SerializationExpansionType { get }

    /// The access level that the macro should use for serialization protocol conformances
    var accessLevel: SerializationDeclarationAccessLevel { get }

    /// The serializable/deserializable/combined protocol names.
    var serializableProtocolName: String { get }
    var deserializableProtocolName: String { get }
    var combinedProtocolName: String { get }
    
    /// The protocol names to use for Fields
    var serializableFieldProtocolName: String { get }
    var deserializableFieldProtocolName: String { get }
    var combinedFieldProtocolName: String { get }

    /// The name of the generated Fields type used in serialize/deserialize references.
    var fieldTypeName: String { get }

    /// Whether the generated field enum should include an "unknown" case
    func fieldTypeIncludesUnknownCase(withExpansionTypeOverride: SerializationExpansionType?) -> Bool

    /// The deserializer parameter type in the deserialize function signature (without `consuming`)
    var deserializerType: String { get }

    /// The struct deserializer type for per-case deserialize methods (e.g. "some JSONDictionaryDeserializer & ~Escapable")
    var structDeserializerType: String { get }

    /// The serializer parameter type in the serialize function signature (without `consuming`)
    var serializerType: String { get }

    /// The same expansion, with a different direction.
    func withType(_ type: SerializationExpansionType) -> Self
}

extension SerializationExpansion {
    var ownMacroNames: Set<String> {
        [combinedProtocolName, serializableProtocolName, deserializableProtocolName]
    }
    
    func protocolName(for type: SerializationExpansionType) -> String {
        switch type {
        case .both: combinedProtocolName
        case .serializationOnly: serializableProtocolName
        case .deserializationOnly: deserializableProtocolName
        }
    }
    
    var currentProtocolName: String {
        protocolName(for: self.type)
    }
    
    func combinesIntoBidirectionalSerialization(with otherProtocolName: String) -> Bool {
        if type == .both || otherProtocolName == combinedProtocolName {
            return true
        }
        return switch (currentProtocolName, otherProtocolName) {
        case (serializableProtocolName, deserializableProtocolName), (deserializableProtocolName, serializableProtocolName): true
        default: false
        }
    }
    
    func fieldTypeProtocolName(forExpansionType expansionType: SerializationExpansionType) -> String {
        switch expansionType {
        case .serializationOnly: serializableFieldProtocolName
        case .deserializationOnly: deserializableFieldProtocolName
        case .both: combinedFieldProtocolName
        }
    }
    func fieldTypeIncludesUnknownCase() -> Bool {
        self.fieldTypeIncludesUnknownCase(withExpansionTypeOverride: nil)
    }
    
    func fieldTypeIncludesUnknownCase(withExpansionTypeOverride override: SerializationExpansionType?) -> Bool {
        (override ?? self.type).defaultSerializationFieldIncludesUnknownCase
    }
}

// MARK: - Peer Macro Detection

/// Returns true if the given attribute name looks like a serialization macro
/// (ends in "Serialization", "Serializable", or "Deserializable").
private func isSerializationMacroName(_ name: String) -> Bool {
    name.hasSuffix("Serialization") || name.hasSuffix("Serializable") || name.hasSuffix("Deserializable")
}

/// Encapsulates the results of peer macro detection for a serialization macro expansion.
struct PeerMacroInfo {
    /// Whether a serialization macro from a DIFFERENT format is present (e.g. @CommonSerializable @CommonDeserializable on a @JSONSerializable @JSONDeserializable type).
    let multiFormat: Bool
    /// Whether this macro is the first serialization macro attribute lexically on the declaration.
    let isFirst: Bool
    /// When there are matched peer macros (e.g. @JSONDeserializable alongside @JSONSerializable), this overrides the default expansion for the field types to .both
    let fieldsExpansionOverride: SerializationExpansionType?
    /// Whether this macro is the first of its own format; only that macro emits the per-format wrapper Fields type.
    let isFirstOfFormat: Bool
}

/// Computes all peer macro detection info for the given node, declaration, and expansion.
func detectPeerMacros(
    node: AttributeSyntax,
    declaration: some DeclGroupSyntax,
    expansion: some SerializationExpansion
) -> PeerMacroInfo {
    let nodeId = node.attributeName.as(IdentifierTypeSyntax.self)
    let nodeName = nodeId?.name.text

    var multiFormat = false
    var isFirst = true
    var hasSameFormatPeer = false
    var foundFirstSerialization = false
    var foundFirstOfFormat = false
    var isFirstOfFormat = true

    for element in declaration.attributes {
        guard let attr = element.as(AttributeSyntax.self),
              let id = attr.attributeName.as(IdentifierTypeSyntax.self) else { continue }
        let name = id.name.text

        guard isSerializationMacroName(name) else { continue }

        if expansion.ownMacroNames.contains(name), !foundFirstOfFormat {
            foundFirstOfFormat = true
            if name != nodeName { isFirstOfFormat = false }
        }

        // Different-format peer detection
        if !expansion.ownMacroNames.contains(name) {
            multiFormat = true
        }

        // isFirst: is our node the first serialization macro?
        if !foundFirstSerialization {
            foundFirstSerialization = true
            if name != nodeName {
                isFirst = false
            }
        }

        // Same-format peer detection (only relevant for non-.both expansions)
        if expansion.type != .both && expansion.combinesIntoBidirectionalSerialization(with: name) {
            hasSameFormatPeer = true
        }
    }

    return PeerMacroInfo(
        multiFormat: multiFormat,
        isFirst: isFirst,
        fieldsExpansionOverride: hasSameFormatPeer ? .both : nil,
        isFirstOfFormat: isFirstOfFormat
    )
}

// MARK: - Serialization Type Declaration

/// Abstracts over struct and enum declarations for serialization macro expansion.
/// Validates the declaration, extracts the relevant data, and provides methods
/// to generate the serialization field, serializable, and deserializable extensions.
enum SerializationTypeDeclaration {
    case structDecl(typeName: TokenSyntax, properties: [DetailedStoredProperty])
    case enumDecl(typeName: TokenSyntax, cases: [EnumCaseInfo])

    init?(
        attachedTo declaration: some DeclGroupSyntax,
        for node: AttributeSyntax,
        providingExtensionsOf type: some TypeSyntaxProtocol,
        in context: some MacroExpansionContext
    ) {
        let typeName: TokenSyntax
        if let identifierType = type.as(IdentifierTypeSyntax.self) {
            typeName = identifierType.name
        } else {
            typeName = TokenSyntax(.identifier(type.trimmedDescription), presence: .present)
        }
        
        if declaration.is(EnumDeclSyntax.self) {
            guard let cases = extractEnumCases(from: declaration.memberBlock, for: node, in: context) else {
                return nil
            }
            self = .enumDecl(typeName: typeName, cases: cases)
        } else if declaration.is(StructDeclSyntax.self) {
            guard let properties = extractDetailedStoredProperties(from: declaration.memberBlock, for: node, peerAttributes: declaration.attributes, in: context) else {
                return nil
            }
            self = .structDecl(typeName: typeName, properties: properties)
        } else {
            context.diagnose(.init(
                node: node,
                message: SharedMacroDiagnostic.notAStructOrEnum(macroName: node.attributeName.trimmedDescription)
            ))
            return nil
        }
    }

    func makeFieldsExtension(expansion: some SerializationExpansion, peers: PeerMacroInfo) -> [ExtensionDeclSyntax] {
        switch self {
        case .structDecl(let typeName, let properties):
            return SerializationMacros.makeFieldsExtension(for: typeName, from: properties, expansion: expansion, peers: peers)
        case .enumDecl(let typeName, let cases):
            return makeEnumFieldsExtension(for: typeName, from: cases, expansion: expansion, peers: peers)
        }
    }

    func makeSerializableExtension(expansion: some SerializationExpansion, peers: PeerMacroInfo, in context: some MacroExpansionContext) -> [ExtensionDeclSyntax] {
        let ext: ExtensionDeclSyntax?
        switch self {
        case .structDecl(let typeName, let properties):
            ext = SerializationMacros.makeSerializableExtension(for: typeName, with: properties, expansion: expansion, peerInfo: peers)
        case .enumDecl(let typeName, let cases):
            ext = makeEnumSerializableExtension(for: typeName, with: cases, expansion: expansion, peerInfo: peers, in: context)
        }
        return [ext].compactMap { $0 }
    }

    func makeDeserializableExtension(expansion: some SerializationExpansion, peers: PeerMacroInfo, in context: some MacroExpansionContext) -> [ExtensionDeclSyntax] {
        switch self {
        case .structDecl(let typeName, let properties):
            if let ext = SerializationMacros.makeDeserializableExtension(for: typeName, with: properties, expansion: expansion, peerInfo: peers) {
                return [ext]
            }
            return []
        case .enumDecl(let typeName, let cases):
            return makeEnumDeserializableExtension(for: typeName, with: cases, expansion: expansion, peerInfo: peers, in: context)
        }
    }
}

// MARK: - Shared Property Extraction

func extractDetailedStoredProperties(
    from members: MemberBlockSyntax,
    for node: AttributeSyntax,
    peerAttributes: AttributeListSyntax,
    in context: some MacroExpansionContext
) -> [DetailedStoredProperty]? {
    var properties: [DetailedStoredProperty] = []
    let macroName = node.attributeName.trimmedDescription
    let hasSerializablePeer: Bool = {
        guard macroName.hasSuffix("Deserializable") else { return false }
        let peer = String(macroName.dropLast("Deserializable".count)) + "Serializable"
        return peerAttributes.contains { $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == peer }
    }()

    for member in members.members {
        guard let varDecl = member.decl.as(VariableDeclSyntax.self) else {
            continue
        }

        if varDecl.modifiers.contains(where: {
            $0.name.tokenKind == .keyword(.static) || $0.name.tokenKind == .keyword(.lazy)
        }) {
            continue
        }

        let customKey = customSerializedName(from: varDecl.attributes)
        let defaultExpr = defaultValueExpression(from: varDecl.attributes)
        let aliases = deserializableAliases(from: varDecl.attributes)
        if (customKey != nil || defaultExpr != nil || !aliases.isEmpty) && varDecl.bindings.count > 1 {
            context.diagnose(.init(
                node: Syntax(varDecl),
                message: SharedMacroDiagnostic.serializedNameOnMultipleBindings
            ))
            continue
        }
        let (serializationStrat, deserializationStrat) = serializationStrategies(from: varDecl.attributes, for: node, hasSerializablePeer: hasSerializablePeer, in: context)

        for binding in varDecl.bindings {
            if let accessorBlock = binding.accessorBlock {
                switch accessorBlock.accessors {
                case .getter:
                    continue
                case .accessors(let accessors):
                    let hasGetOrSet = accessors.contains {
                        $0.accessorSpecifier.tokenKind == .keyword(.get) ||
                        $0.accessorSpecifier.tokenKind == .keyword(.set)
                    }
                    if hasGetOrSet {
                        continue
                    }
                }
            }

            guard let pattern = binding.pattern.as(IdentifierPatternSyntax.self) else {
                continue
            }

            guard let typeAnnotation = binding.typeAnnotation else {
                context.diagnose(.init(
                    node: Syntax(binding),
                    message: SharedMacroDiagnostic.missingTypeAnnotation(macroName: node.attributeName.trimmedDescription)
                ))
                return nil
            }

            let propertyName = pattern.identifier.trimmedDescription
            let key = customKey ?? propertyName

            let type = typeAnnotation.type
            let isOptional: Bool
            let typeName: String

            if let optionalType = type.as(OptionalTypeSyntax.self) {
                isOptional = true
                typeName = optionalType.wrappedType.trimmedDescription
            } else if let iuoType = type.as(ImplicitlyUnwrappedOptionalTypeSyntax.self) {
                isOptional = true
                typeName = iuoType.wrappedType.trimmedDescription
            } else {
                isOptional = false
                typeName = type.trimmedDescription
            }
          
            let resolvedDefaultExpr = defaultExpr ?? binding.initializer?.value.trimmedDescription
          
            properties.append(DetailedStoredProperty(
                name: propertyName,
                key: key,
                aliases: aliases,
                typeName: typeName,
                isOptional: isOptional,
                defaultExpr: resolvedDefaultExpr,
                serializationStrategy: serializationStrat,
                deserializationStrategy: deserializationStrat
            ))
        }
    }

    return properties
}

// MARK: - Access Level

enum SerializationDeclarationAccessLevel {
    case `public`
    case `package`
    case unspecified
    
    var inlineDeclPrefix: String {
        switch self {
        case .public: "public "
        case .package: "package "
        case .unspecified: ""
        }
    }
}

/// Returns the access-level modifier (with trailing space) that should be applied to
/// members generated inside an extension of `declaration`, or `""` when no modifier is needed.
func accessLevel(of declaration: some DeclGroupSyntax) -> SerializationDeclarationAccessLevel {
    for modifier in declaration.modifiers {
        switch modifier.name.tokenKind {
        case .keyword(.public), .keyword(.open):
            return .public
        case .keyword(.package):
            return .package
        default:
            continue
        }
    }
    return .unspecified
}

// MARK: - Enum Case Extraction

func extractEnumCases(
    from members: MemberBlockSyntax,
    for node: AttributeSyntax,
    in context: some MacroExpansionContext
) -> [EnumCaseInfo]? {
    var cases: [EnumCaseInfo] = []

    for member in members.members {
        guard let caseDecl = member.decl.as(EnumCaseDeclSyntax.self) else {
            continue
        }

        let customKey = customSerializedName(from: caseDecl.attributes)
        let aliases = deserializableAliases(from: caseDecl.attributes)

        for element in caseDecl.elements {
            let caseName = element.name.trimmedDescription
            let key = customKey ?? caseName
            var parameters: [EnumCaseAssociatedValue] = []

            if let paramClause = element.parameterClause {
                for (index, param) in paramClause.parameters.enumerated() {
                    var label = param.firstName?.trimmedDescription
                    if label == "_" { label = nil }
                    let serializedName = label ?? "_\(index)"
                    let typeName = param.type.trimmedDescription
                    parameters.append(EnumCaseAssociatedValue(label: label, serializedName: serializedName, typeName: typeName))
                }
            }

            cases.append(EnumCaseInfo(name: caseName, key: key, aliases: aliases, associatedValues: parameters))
        }
    }

    return cases
}

// MARK: - Attribute Parsing Utilities

func customSerializedName(from attributes: AttributeListSyntax) -> String? {
    for attribute in attributes {
        guard let attr = attribute.as(AttributeSyntax.self),
              let identifierType = attr.attributeName.as(IdentifierTypeSyntax.self),
              identifierType.name.trimmedDescription == "SerializedName",
              let arguments = attr.arguments?.as(LabeledExprListSyntax.self),
              let firstArg = arguments.first,
              let stringLiteral = firstArg.expression.as(StringLiteralExprSyntax.self),
              let segment = stringLiteral.segments.first?.as(StringSegmentSyntax.self) else {
            continue
        }
        return segment.content.text
    }
    return nil
}

func deserializableAliases(from attributes: AttributeListSyntax) -> [String] {
    var aliases: [String] = []
    for attribute in attributes {
        guard let attr = attribute.as(AttributeSyntax.self),
              let identifierType = attr.attributeName.as(IdentifierTypeSyntax.self),
              identifierType.name.trimmedDescription == "DeserializationAlias",
              let arguments = attr.arguments?.as(LabeledExprListSyntax.self) else {
            continue
        }
        for arg in arguments {
            if let stringLiteral = arg.expression.as(StringLiteralExprSyntax.self),
               let segment = stringLiteral.segments.first?.as(StringSegmentSyntax.self) {
                aliases.append(segment.content.text)
            }
        }
    }
    return aliases
}

func defaultValueExpression(from attributes: AttributeListSyntax) -> String? {
    for attribute in attributes {
        guard let attr = attribute.as(AttributeSyntax.self),
              let identifierType = attr.attributeName.as(IdentifierTypeSyntax.self),
              identifierType.name.trimmedDescription == "DeserializationDefault",
              let arguments = attr.arguments?.as(LabeledExprListSyntax.self),
              let firstArg = arguments.first else {
            continue
        }
        return firstArg.expression.trimmedDescription
    }
    return nil
}

func serializationStrategies(from attributes: AttributeListSyntax, for macro: AttributeSyntax, hasSerializablePeer: Bool, in context: some MacroExpansionContext) -> (serialization: PropertySerializationStrategy?, deserialization: PropertySerializationStrategy?) {
    var serialization: PropertySerializationStrategy?
    var deserialization: PropertySerializationStrategy?
    let macroName = macro.attributeName.trimmedDescription
    let macroIsDeserialization = macroName.hasSuffix("Deserializable")
    let macroIsSerialization = macroName.hasSuffix("Serializable")
    var sharedSerializeBy: AttributeSyntax?
    for attribute in attributes {
        guard let attrSyntax = attribute.as(AttributeSyntax.self),
              let identifierType = attrSyntax.attributeName.as(IdentifierTypeSyntax.self) else {
            continue
        }

        switch identifierType.name.trimmedDescription {
        case "SerializeBy" where !macroIsDeserialization:
            serialization = serializationStrategy(from: attrSyntax, in: context)
        case "SerializeBy" where hasSerializablePeer:
            sharedSerializeBy = attrSyntax
        case "DeserializeBy" where !macroIsSerialization:
            deserialization = serializationStrategy(from: attrSyntax, in: context)
        default: continue
        }
    }
    if deserialization == nil, let sharedSerializeBy {
        deserialization = serializationStrategy(from: sharedSerializeBy, reportingDiagnostics: false, in: context)
    }
    return (serialization, deserialization)
}

func serializationStrategy(from attribute: AttributeSyntax, reportingDiagnostics: Bool = true, in context: some MacroExpansionContext) -> PropertySerializationStrategy? {
    guard let arguments = attribute.arguments?.as(LabeledExprListSyntax.self) else {
        return nil
    }
    var argumentIterator = arguments.makeIterator()
    guard let first = argumentIterator.next() else {
        return nil
    }
    return .init(strategy: translateStrategyExpression(first.expression, attributeName: attribute.attributeName.trimmedDescription, quiet: !reportingDiagnostics, in: context))
}

/// Recursively translates a strategy expression AST into the real strategy
/// protocol function-call forms expected in generated code.
///
/// - Array literals: `[.dateFormat(.iso8601)]` → `.array(.dateFormat(.iso8601))`
/// - Dictionary literals: `[.losslessStringConversion : .pass]` → `.dictionary(key: .losslessStringConversion(), value: .passthrough())`
/// - Bare member access: `.pass` → `.passthrough()`, `.losslessStringConversion` → `.losslessStringConversion()`
/// - Function calls: arguments are recursed into for nested translation.
/// - Nested literals are handled recursively.
private func translateStrategyExpression(_ expr: ExprSyntax, attributeName: String, quiet: Bool, in context: some MacroExpansionContext) -> String {
    func report(_ node: Syntax, _ message: SharedMacroDiagnostic) {
        if !quiet { context.diagnose(.init(node: node, message: message)) }
    }
    if let arrayExpr = expr.as(ArrayExprSyntax.self) {
        let elements = Array(arrayExpr.elements)
        guard elements.count == 1, let element = elements.first else {
            report(Syntax(arrayExpr), SharedMacroDiagnostic.strategyArrayMustHaveOneElement(attribute: attributeName))
            return expr.trimmedDescription
        }
        return ".array(\(translateStrategyExpression(element.expression, attributeName: attributeName, quiet: quiet, in: context)))"
    }
    if let dictExpr = expr.as(DictionaryExprSyntax.self) {
        guard case .elements(let elements) = dictExpr.content else {
            // [:]  — empty dictionary literal
            report(Syntax(dictExpr), SharedMacroDiagnostic.strategyDictionaryMustHaveOnePair(attribute: attributeName))
            return expr.trimmedDescription
        }
        let elementArray = Array(elements)
        guard elementArray.count == 1, let element = elementArray.first else {
            report(Syntax(dictExpr), SharedMacroDiagnostic.strategyDictionaryMustHaveOnePair(attribute: attributeName))
            return expr.trimmedDescription
        }
        let key = translateStrategyExpression(element.key, attributeName: attributeName, quiet: quiet, in: context)
        let value = translateStrategyExpression(element.value, attributeName: attributeName, quiet: quiet, in: context)
        return ".dictionary(key: \(key), value: \(value))"
    }
    // Bare member access: `.pass`, `.losslessStringConversion`
    if let memberAccess = expr.as(MemberAccessExprSyntax.self),
       memberAccess.base == nil {
        let name = memberAccess.declName.baseName.text
        switch name {
        case "pass": return ".passthrough()"
        case "losslessStringConversion": return ".losslessStringConversion()"
        default: break
        }
    }
    return expr.trimmedDescription
}

// MARK: - Serialization Fields Generation

/// Unified function for generating serialization fields with any expansion kind.
/// When `peers.multiFormat` is true and `peers.isFirst` is true, generates a base Fields enum + wrapper struct.
/// When `peers.multiFormat` is true and `peers.isFirst` is false, generates only the wrapper struct.
/// When `peers.multiFormat` is false, generates the current format-specific enum directly.
func makeFieldsExtension(
    for typeName: TokenSyntax,
    from properties: [DetailedStoredProperty],
    expansion: some SerializationExpansion,
    peers: PeerMacroInfo
) -> [ExtensionDeclSyntax] {
    if properties.isEmpty {
        return []
    }

    if !peers.multiFormat {
        // Single macro (or same-format pair): only the first generates fields.
        if !peers.isFirst {
            return []
        }
        // Generate format-specific enum directly.
        if let ext = makeSingleFormatFieldsEnum(for: typeName, from: properties, expansion: expansion, fieldsExpansionOverride: peers.fieldsExpansionOverride) {
            return [ext]
        }
        return []
    }

    // Dual macro (different format): generate base + wrapper
    var results: [ExtensionDeclSyntax] = []

    if peers.isFirst {
        if let base = makeBaseFieldsEnum(for: typeName, from: properties, expansion: expansion) {
            results.append(base)
        }
    }

    if peers.isFirstOfFormat,
       let wrapper = makeWrapperFieldsStruct(for: typeName, from: properties, expansion: peers.fieldsExpansionOverride.map { expansion.withType($0) } ?? expansion) {
        results.append(wrapper)
    }

    return results
}

/// Generates the original format-specific enum (used when no peer macro is present).
/// When `fieldsExpansionOverride` is `.both`, generates as if this were a bidirectional expansion
/// (includes unknown case, key lookup, and combined protocol conformance).
/// This handles the case where @JSONSerializable + @JSONDeserializable are used together.
private func makeSingleFormatFieldsEnum(
    for typeName: TokenSyntax,
    from properties: [DetailedStoredProperty],
    expansion: some SerializationExpansion,
    fieldsExpansionOverride: SerializationExpansionType? = nil
) -> ExtensionDeclSyntax? {
    let includesUnknown = expansion.fieldTypeIncludesUnknownCase(withExpansionTypeOverride: fieldsExpansionOverride)
    let effectiveFieldExpansionType = fieldsExpansionOverride ?? expansion.type
    let includesKeyLookup = effectiveFieldExpansionType.requiresSerializationFieldLookup
    let protocolName = expansion.fieldTypeProtocolName(forExpansionType: effectiveFieldExpansionType)

    let casesList = properties.map { "case \($0.name)" } + (includesUnknown ? ["case unknown"] : [])
    let cases = casesList.joined(separator: "\n")

    let switchCasesList = properties.map {
        "case .\($0.name): \"\($0.key)\""
    } + (includesUnknown ? ["case .unknown: fatalError()"] : [])
    let joinedSwitchCases = switchCasesList.joined(separator: "\n")

    let decl: DeclSyntax
    if includesKeyLookup {
        let fieldForKeyCasesList = properties.flatMap { prop -> [String] in
            var cases = ["case \"\(prop.key)\": .\(prop.name)"]
            for alias in prop.aliases {
                cases.append("case \"\(alias)\": .\(prop.name)")
            }
            return cases
        }
        let fieldForKeyCases = fieldForKeyCasesList.joined(separator: "\n")

        let defaultCase = includesUnknown ? ".unknown" : "throw .unknownKey(key)"

        decl = """
        extension \(typeName) {
            enum \(raw: expansion.fieldTypeName): \(raw: protocolName) {
                \(raw: cases)

                @_transparent
                var staticString: StaticString {
                    switch self {
                    \(raw: joinedSwitchCases)
                    }
                }

                static func field(for key: UTF8Span) throws(DeserializationError) -> \(raw: expansion.fieldTypeName) {
                    switch UTF8SpanComparator(key) {
                    \(raw: fieldForKeyCases)
                    default:
                        \(raw: defaultCase)
                    }
                }
            }
        }
        """
    } else {
        decl = """
        extension \(typeName) {
            enum \(raw: expansion.fieldTypeName): \(raw: protocolName) {
                \(raw: cases)

                @_transparent
                var staticString: StaticString {
                    switch self {
                    \(raw: joinedSwitchCases)
                    }
                }
            }
        }
        """
    }
    return decl.as(ExtensionDeclSyntax.self)
}

/// Generates the shared base Fields enum (cases + staticString + field(for:comparator:)).
/// The base always includes the `unknown` case and `field(for:comparator:)` since the peer macro may need deserialization.
private func makeBaseFieldsEnum(
    for typeName: TokenSyntax,
    from properties: [DetailedStoredProperty],
    expansion: some SerializationExpansion
) -> ExtensionDeclSyntax? {
    // Base always includes unknown and key lookup since the peer macro may need them.
    let casesList = properties.map { "case \($0.name)" } + ["case unknown"]
    let cases = casesList.joined(separator: "\n")

    let switchCasesList = properties.map {
        "case .\($0.name): \"\($0.key)\""
    } + ["case .unknown: fatalError()"]
    let joinedSwitchCases = switchCasesList.joined(separator: "\n")

    let fieldForKeyCasesList = properties.flatMap { prop -> [String] in
        var cases = ["case \"\(prop.key)\": .\(prop.name)"]
        for alias in prop.aliases {
            cases.append("case \"\(alias)\": .\(prop.name)")
        }
        return cases
    }
    let fieldForKeyCases = fieldForKeyCasesList.joined(separator: "\n")

    let decl: DeclSyntax = """
    extension \(typeName) {
        enum Fields {
            \(raw: cases)

            @_transparent
            var staticString: StaticString {
                switch self {
                \(raw: joinedSwitchCases)
                }
            }

            @inline(__always)
            static func field(for key: UTF8Span, comparator: some DeserializationFieldUTF8SpanComparator & ~Escapable) throws(DeserializationError) -> Fields {
                switch comparator {
                \(raw: fieldForKeyCases)
                default:
                    .unknown
                }
            }
        }
    }
    """
    return decl.as(ExtensionDeclSyntax.self)
}

/// Generates a format-specific wrapper struct that delegates to the base Fields enum.
private func makeWrapperFieldsStruct(
    for typeName: TokenSyntax,
    from properties: [DetailedStoredProperty],
    expansion: some SerializationExpansion
) -> ExtensionDeclSyntax? {
    let fieldTypeProtocolName = expansion.fieldTypeProtocolName(forExpansionType: expansion.type)
    let decl: DeclSyntax
    if expansion.type.requiresSerializationFieldLookup {
        decl = """
        extension \(typeName) {
            struct \(raw: expansion.fieldTypeName): \(raw: fieldTypeProtocolName) {
                var base: Fields
                init(_ base: Fields) { self.base = base }

                @_transparent
                var staticString: StaticString {
                    base.staticString
                }

                @inline(__always)
                static func field(for key: UTF8Span) throws(DeserializationError) -> \(raw: expansion.fieldTypeName) {
                    .init(try Fields.field(for: key, comparator: UTF8SpanComparator(key)))
                }
            }
        }
        """
    } else {
        decl = """
        extension \(typeName) {
            struct \(raw: expansion.fieldTypeName): \(raw: fieldTypeProtocolName) {
                var base: Fields
                init(_ base: Fields) { self.base = base }

                @_transparent
                var staticString: StaticString {
                    base.staticString
                }
            }
        }
        """
    }
    return decl.as(ExtensionDeclSyntax.self)
}

// MARK: - Shared Diagnostics

enum SharedMacroDiagnostic: DiagnosticMessage {
    case notAStructOrEnum(macroName: String)
    case serializedNameOnMultipleBindings
    case missingTypeAnnotation(macroName: String)
    case strategyArrayMustHaveOneElement(attribute: String)
    case strategyDictionaryMustHaveOnePair(attribute: String)

    var message: String {
        switch self {
        case .notAStructOrEnum(let macroName):
            return "@\(macroName) can only be applied to structs or enums"
        case .serializedNameOnMultipleBindings:
            return "@SerializedName cannot be applied to a declaration with multiple bindings"
        case .missingTypeAnnotation(let macroName):
            return "@\(macroName) requires all stored properties to have explicit type annotations"
        case .strategyArrayMustHaveOneElement(let attribute):
            return "@\(attribute) array literal must contain exactly one element (the element strategy)"
        case .strategyDictionaryMustHaveOnePair(let attribute):
            return "@\(attribute) dictionary literal must contain exactly one key-value pair (the key and value strategies)"
        }
    }

    var id: String {
        switch self {
        case .notAStructOrEnum: "notAStructOrEnum"
        case .serializedNameOnMultipleBindings: "serializedNameOnMultipleBindings"
        case .missingTypeAnnotation: "missingTypeAnnotation"
        case .strategyArrayMustHaveOneElement: "strategyArrayMustHaveOneElement"
        case .strategyDictionaryMustHaveOnePair: "strategyDictionaryMustHaveOnePair"
        }
    }

    var diagnosticID: MessageID {
        MessageID(domain: "SerializationMacros", id: self.id)
    }

    var severity: DiagnosticSeverity { .error }
}

// MARK: - Serializable Extension Generation

func makeSerializableExtension(
    for typeName: TokenSyntax,
    with properties: [DetailedStoredProperty],
    expansion: some SerializationExpansion,
    peerInfo: PeerMacroInfo
) -> ExtensionDeclSyntax? {
    let accessLevelPrefix = expansion.accessLevel.inlineDeclPrefix
    let extensionDecl: DeclSyntax
    if properties.isEmpty {
        extensionDecl = """
        extension \(typeName): \(raw: expansion.serializableProtocolName) {
            \(raw: accessLevelPrefix)func serialize(to serializer: consuming \(raw: expansion.serializerType)) throws(SerializationError) {
                try serializer.serializeStruct(fieldCount: 0) { _ throws(SerializationError) in
                }
            }
        }
        """
    } else {
        let fieldType = expansion.fieldTypeName
        let serializeStatements: String
        if peerInfo.multiFormat {
            serializeStatements = properties.map { prop in
                if let serializationStrat = prop.serializationStrategy {
                    return """
                    try structSerializer.serialize(field: \(fieldType)(.\(prop.name))) { valueSerializer throws(SerializationError) in try valueSerializer.serialize(self.\(prop.name), using: \(serializationStrat.strategy)) }
                    """
                } else {
                    return "try structSerializer.serialize(field: \(fieldType)(.\(prop.name)), value: self.\(prop.name))"
                }
            }.joined(separator: "\n")
        } else {
            serializeStatements = properties.map { prop in
                if let serializationStrat = prop.serializationStrategy {
                    return """
                    try structSerializer.serialize(field: \(fieldType).\(prop.name)) { valueSerializer throws(SerializationError) in try valueSerializer.serialize(self.\(prop.name), using: \(serializationStrat.strategy)) }
                    """
                } else {
                    return "try structSerializer.serialize(field: \(fieldType).\(prop.name), value: self.\(prop.name))"
                }
            }.joined(separator: "\n")
        }

        let fieldCount = properties.count

        extensionDecl = """
        extension \(typeName): \(raw: expansion.serializableProtocolName) {
            \(raw: accessLevelPrefix)func serialize(to serializer: consuming \(raw: expansion.serializerType)) throws(SerializationError) {
                try serializer.serializeStruct(fieldCount: \(raw: fieldCount)) { structSerializer throws(SerializationError) in
                    \(raw: serializeStatements)
                }
            }
        }
        """
    }

    return extensionDecl.as(ExtensionDeclSyntax.self)
}

// MARK: - Deserializable Extension Generation

func makeDeserializableExtension(
    for typeName: TokenSyntax,
    with properties: [DetailedStoredProperty],
    expansion: some SerializationExpansion,
    peerInfo: PeerMacroInfo
) -> ExtensionDeclSyntax? {
    let accessLevelPrefix = expansion.accessLevel.inlineDeclPrefix
    let decl: DeclSyntax
    if properties.isEmpty {
        decl = """
        extension \(typeName): \(raw: expansion.deserializableProtocolName) {
            \(raw: accessLevelPrefix)static func deserialize(from deserializer: consuming \(raw: expansion.deserializerType)) throws(DeserializationError) -> \(typeName) {
                let structDeserializer = try deserializer.beginStruct()
                try structDeserializer.finish()
                return \(typeName)()
            }
        }
        """
    } else {
        let varDeclarations = properties.map {
            "var \($0.name): \($0.typeName)?"
        }.joined(separator: "\n")

        let switchCases = properties.map { prop in
            let valueProducer: String
            if let strat = prop.deserializationStrategy {
                valueProducer = "structDeserializer.nextValue().deserialize(using: \(strat.strategy))"
            } else if prop.isOptional {
                valueProducer = "structDeserializer.nextValue().deserialize(\(prop.typeName)?.self)"
            } else {
                valueProducer = "structDeserializer.nextValue().deserialize(\(prop.typeName).self)"
            }
            return "case .\(prop.name): \(prop.name) = try \(valueProducer)"
        }.joined(separator: "\n")

        let requiredProperties = properties.filter { $0.isRequired }

        let guardAndReturn: String
        if requiredProperties.isEmpty {
            let args = properties.map { prop -> String in
                if let defaultExpr = prop.defaultExpr {
                    return "\(prop.name): \(prop.name) ?? \(defaultExpr)"
                }
                return "\(prop.name): \(prop.name)"
            }.joined(separator: ", ")
            guardAndReturn = "return \(typeName)(\(args))"
        } else {
            let requiredFieldGuards = requiredProperties.map {
                "guard let \($0.name) else { throw .dataCorrupted(message: \"Missing required field '\($0.key)'\") }"
            }.joined(separator: "\n")
            let args = properties.map { prop -> String in
                if let defaultExpr = prop.defaultExpr {
                    return "\(prop.name): \(prop.name) ?? \(defaultExpr)"
                }
                return "\(prop.name): \(prop.name)"
            }.joined(separator: ", ")
            guardAndReturn = requiredFieldGuards + "\nreturn \(typeName)(\(args))"
        }

        let switchExpr = peerInfo.multiFormat ? "_field.base" : "_field"

        decl = """
        extension \(typeName): \(raw: expansion.deserializableProtocolName) {
            \(raw: accessLevelPrefix)static func deserialize(from deserializer: consuming \(raw: expansion.deserializerType)) throws(DeserializationError) -> \(typeName) {
                var structDeserializer = try deserializer.beginStruct()
                \(raw: varDeclarations)
                while let _field = try structDeserializer.nextField(\(raw: expansion.fieldTypeName).self) {
                    switch \(raw: switchExpr) {
                    \(raw: switchCases)
                    case .unknown: try structDeserializer.nextValue().skip()
                    }
                }
                try structDeserializer.finish()
                \(raw: guardAndReturn)
            }
        }
        """
    }

    return decl.as(ExtensionDeclSyntax.self)
}

// MARK: - Enum Serialization Fields Generation

/// Generates the Fields extension(s) for an enum type's case names,
/// along with per-case field enums for cases with associated values.
func makeEnumFieldsExtension(
    for typeName: TokenSyntax,
    from cases: [EnumCaseInfo],
    expansion: some SerializationExpansion,
    peers: PeerMacroInfo
) -> [ExtensionDeclSyntax] {
    if cases.isEmpty {
        return []
    }

    if !peers.multiFormat {
        // Single macro (or same-format pair): only the first generates fields.
        if !peers.isFirst {
            return []
        }
        // Generate format-specific enum directly.
        if let ext = makeSingleFormatEnumFields(for: typeName, from: cases, expansion: expansion, fieldsExpansionOverride: peers.fieldsExpansionOverride) {
            return [ext]
        }
        return []
    }

    // Dual macro (different format): generate base + wrapper
    var results: [ExtensionDeclSyntax] = []

    if peers.isFirst {
        if let base = makeBaseEnumFields(for: typeName, from: cases, expansion: expansion) {
            results.append(base)
        }
    }

    if peers.isFirstOfFormat,
       let wrapper = makeEnumWrapperFieldsStruct(for: typeName, from: cases, expansion: peers.fieldsExpansionOverride.map { expansion.withType($0) } ?? expansion) {
        results.append(wrapper)
    }

    return results
}

/// Generates the original format-specific enum Fields for an enum type (single macro case).
/// When `fieldsExpansionOverride` is `.both`, generates as if this were a bidirectional expansion.
private func makeSingleFormatEnumFields(
    for typeName: TokenSyntax,
    from cases: [EnumCaseInfo],
    expansion: some SerializationExpansion,
    fieldsExpansionOverride: SerializationExpansionType? = nil
) -> ExtensionDeclSyntax? {
    let effectiveFieldExpansionType = fieldsExpansionOverride ?? expansion.type
    let includesKeyLookup = (fieldsExpansionOverride ?? expansion.type).requiresSerializationFieldLookup
    let protocolName = expansion.fieldTypeProtocolName(forExpansionType: effectiveFieldExpansionType)

    let casesList = cases.map { "case \($0.name)" }
    let joinedCases = casesList.joined(separator: "\n")

    let switchCasesList = cases.map {
        "case .\($0.name): \"\($0.key)\""
    }
    let joinedSwitchCases = switchCasesList.joined(separator: "\n")

    // Generate per-case field enums for cases with associated values
    let perCaseFieldEnums = generatePerCaseFieldEnums(for: typeName, from: cases, expansion: expansion, fieldsExpansionOverride: fieldsExpansionOverride)
    let perCaseSection = perCaseFieldEnums.isEmpty ? "" : "\n\n\(perCaseFieldEnums)"

    let decl: DeclSyntax
    if includesKeyLookup {
        let fieldForKeyCasesList = cases.flatMap { c -> [String] in
            var entries = ["case \"\(c.key)\": .\(c.name)"]
            for alias in c.aliases {
                entries.append("case \"\(alias)\": .\(c.name)")
            }
            return entries
        }
        let fieldForKeyCases = fieldForKeyCasesList.joined(separator: "\n")

        decl = """
        extension \(typeName) {
        enum \(raw: expansion.fieldTypeName): \(raw: protocolName) {
        \(raw: joinedCases)

        @_transparent
        var staticString: StaticString {
            switch self {
            \(raw: joinedSwitchCases)
            }
        }

        static func field(for key: UTF8Span) throws(DeserializationError) -> \(raw: expansion.fieldTypeName) {
            switch UTF8SpanComparator(key) {
            \(raw: fieldForKeyCases)
            default:
                throw .unknownKey(key)
            }
        }\(raw: perCaseSection)
        }
        }
        """
    } else {
        decl = """
        extension \(typeName) {
        enum \(raw: expansion.fieldTypeName): \(raw: protocolName) {
        \(raw: joinedCases)

        @_transparent
        var staticString: StaticString {
            switch self {
            \(raw: joinedSwitchCases)
            }
        }\(raw: perCaseSection)
        }
        }
        """
    }
    return decl.as(ExtensionDeclSyntax.self)
}

/// Generates the shared base Fields enum for an enum type (with per-case field enums).
/// The base always includes `field(for:comparator:)` since the peer macro may need deserialization.
private func makeBaseEnumFields(
    for typeName: TokenSyntax,
    from cases: [EnumCaseInfo],
    expansion: some SerializationExpansion
) -> ExtensionDeclSyntax? {
    let casesList = cases.map { "case \($0.name)" }
    let joinedCases = casesList.joined(separator: "\n")

    let switchCasesList = cases.map {
        "case .\($0.name): \"\($0.key)\""
    }
    let joinedSwitchCases = switchCasesList.joined(separator: "\n")

    let fieldForKeyCasesList = cases.flatMap { c -> [String] in
        var entries = ["case \"\(c.key)\": .\(c.name)"]
        for alias in c.aliases {
            entries.append("case \"\(alias)\": .\(c.name)")
        }
        return entries
    }
    let fieldForKeyCases = fieldForKeyCasesList.joined(separator: "\n")

    // Generate base per-case field enums for cases with associated values
    let basePerCaseFieldEnums = generateBasePerCaseFieldEnums(for: typeName, from: cases)
    let perCaseSection = basePerCaseFieldEnums.isEmpty ? "" : "\n\n\(basePerCaseFieldEnums)"

    let decl: DeclSyntax = """
    extension \(typeName) {
    enum Fields {
    \(raw: joinedCases)

    @_transparent
    var staticString: StaticString {
        switch self {
        \(raw: joinedSwitchCases)
        }
    }

    @inline(__always)
    static func field(for key: UTF8Span, comparator: some DeserializationFieldUTF8SpanComparator & ~Escapable) throws(DeserializationError) -> Fields {
        switch comparator {
        \(raw: fieldForKeyCases)
        default:
            throw .unknownKey(key)
        }
    }\(raw: perCaseSection)
    }
    }
    """
    return decl.as(ExtensionDeclSyntax.self)
}

/// Generates base per-case field enums for enum cases with associated values.
/// These live inside the shared `Fields` enum and contain cases, `staticString`,
/// and a generic `field(for:comparator:)` method.
private func generateBasePerCaseFieldEnums(
    for typeName: TokenSyntax,
    from cases: [EnumCaseInfo]
) -> String {
    let casesWithAssociatedValues = cases.filter { $0.hasAssociatedValues }
    if casesWithAssociatedValues.isEmpty { return "" }

    let perCaseFieldEnums = casesWithAssociatedValues.map { enumCase -> String in
        let fieldsEnumName = "\(capitalizedCaseName(enumCase.name))Fields"
        let fieldCases = enumCase.associatedValues.map { "case \($0.serializedName)" }.joined(separator: "\n")
        let fieldSwitchCases = enumCase.associatedValues.map {
            "case .\($0.serializedName): \"\($0.serializedName)\""
        }.joined(separator: "\n")

        let fieldForKeyCases = enumCase.associatedValues.map {
            "case \"\($0.serializedName)\": .\($0.serializedName)"
        }.joined(separator: "\n")

        return """
        enum \(fieldsEnumName) {
        \(fieldCases)

        @_transparent
        var staticString: StaticString {
            switch self {
            \(fieldSwitchCases)
            }
        }

        @inline(__always)
        static func field(for key: UTF8Span, comparator: some DeserializationFieldUTF8SpanComparator & ~Escapable) throws(DeserializationError) -> \(fieldsEnumName) {
            switch comparator {
            \(fieldForKeyCases)
            default:
                throw .unknownKey(key)
            }
        }
        }
        """
    }.joined(separator: "\n\n")
    return perCaseFieldEnums
}

/// Generates a format-specific wrapper struct for an enum type (with per-case wrapper structs).
private func makeEnumWrapperFieldsStruct(
    for typeName: TokenSyntax,
    from cases: [EnumCaseInfo],
    expansion: some SerializationExpansion
) -> ExtensionDeclSyntax? {
    // Generate per-case field wrapper structs that live inside the wrapper struct
    let fieldProtocolName = expansion.fieldTypeProtocolName(forExpansionType: expansion.type)
    let perCaseFieldWrappers = generatePerCaseFieldWrapperStructs(for: typeName, from: cases, expansion: expansion)
    let perCaseSection = perCaseFieldWrappers.isEmpty ? "" : "\n\n\(perCaseFieldWrappers)"

    let decl: DeclSyntax
    if expansion.type.requiresSerializationFieldLookup {
        decl = """
        extension \(typeName) {
        struct \(raw: expansion.fieldTypeName): \(raw: fieldProtocolName) {
        var base: Fields
        init(_ base: Fields) { self.base = base }

        @_transparent
        var staticString: StaticString {
            base.staticString
        }

        @inline(__always)
        static func field(for key: UTF8Span) throws(DeserializationError) -> \(raw: expansion.fieldTypeName) {
            .init(try Fields.field(for: key, comparator: UTF8SpanComparator(key)))
        }\(raw: perCaseSection)
        }
        }
        """
    } else {
        decl = """
        extension \(typeName) {
        struct \(raw: expansion.fieldTypeName): \(raw: fieldProtocolName) {
        var base: Fields
        init(_ base: Fields) { self.base = base }

        @_transparent
        var staticString: StaticString {
            base.staticString
        }\(raw: perCaseSection)
        }
        }
        """
    }
    return decl.as(ExtensionDeclSyntax.self)
}

/// Generates per-case nested field enums for enum cases with associated values.
/// Returns content with minimal indentation (suitable for insertion into a DeclSyntax literal
/// where the enum is at 0-relative indentation). The caller can add extra indentation if needed.
private func generatePerCaseFieldEnums(
    for typeName: TokenSyntax,
    from cases: [EnumCaseInfo],
    expansion: some SerializationExpansion,
    fieldsExpansionOverride: SerializationExpansionType? = nil
) -> String {
    let casesWithAssociatedValues = cases.filter { $0.hasAssociatedValues }
    let effectiveFieldExpansionType = fieldsExpansionOverride ?? expansion.type
    let includesKeyLookup = effectiveFieldExpansionType.requiresSerializationFieldLookup
    let includesDeserialize = effectiveFieldExpansionType != .serializationOnly
    let protocolName = expansion.fieldTypeProtocolName(forExpansionType: effectiveFieldExpansionType)
    let perCaseFieldEnums = casesWithAssociatedValues.map { enumCase -> String in
        let fieldsEnumName = "\(capitalizedCaseName(enumCase.name))Fields"
        let fieldCases = enumCase.associatedValues.map { "case \($0.serializedName)" }.joined(separator: "\n")
        let fieldSwitchCases = enumCase.associatedValues.map {
            "case .\($0.serializedName): \"\($0.serializedName)\""
        }.joined(separator: "\n")

        let deserializeSection: String
        if includesDeserialize {
            let varDeclarations = enumCase.associatedValues.map {
                "var \($0.serializedName): \($0.typeName)?"
            }.joined(separator: "\n        ")

            let deserializeSwitchCases = enumCase.associatedValues.map {
                "case .\($0.serializedName): \($0.serializedName) = try deserializer.nextValue().deserialize(\($0.typeName).self)"
            }.joined(separator: "\n            ")

            let guardLetNames = enumCase.associatedValues.map { "let \($0.serializedName)" }.joined(separator: ", ")

            let args = enumCase.associatedValues.map { param -> String in
                if param.label != nil {
                    return "\(param.serializedName): \(param.serializedName)"
                } else {
                    return "\(param.serializedName)"
                }
            }.joined(separator: ", ")

            deserializeSection = """


                static func deserialize(from deserializer: consuming \(expansion.structDeserializerType)) throws(DeserializationError) -> \(typeName) {
                    \(varDeclarations)
                    while let _field = try deserializer.nextField(\(fieldsEnumName).self) {
                        switch _field {
                        \(deserializeSwitchCases)
                        }
                    }
                    try deserializer.finish()
                    guard \(guardLetNames) else {
                        throw .dataCorrupted(message: "Missing required fields")
                    }
                    return .\(enumCase.name)(\(args))
                }
            """
        } else {
            deserializeSection = ""
        }

        if includesKeyLookup {
            let fieldForKeyCases = enumCase.associatedValues.map {
                "case \"\($0.serializedName)\": .\($0.serializedName)"
            }.joined(separator: "\n")

            return """
            enum \(fieldsEnumName): \(protocolName) {
                \(fieldCases)

                @_transparent
                var staticString: StaticString {
                    switch self {
                    \(fieldSwitchCases)
                    }
                }

                static func field(for key: UTF8Span) throws(DeserializationError) -> \(fieldsEnumName) {
                    switch UTF8SpanComparator(key) {
                    \(fieldForKeyCases)
                    default:
                        throw .unknownKey(key)
                    }
                }\(deserializeSection)
            }
            """
        } else {
            return """
            enum \(fieldsEnumName): \(protocolName) {
                \(fieldCases)

                @_transparent
                var staticString: StaticString {
                    switch self {
                    \(fieldSwitchCases)
                    }
                }\(deserializeSection)
            }
            """
        }
    }.joined(separator: "\n\n")
    return perCaseFieldEnums
}

/// Generates per-case wrapper structs for enum cases with associated values (multi-format case).
/// These wrap the base `Fields.XxxFields` enum and add format-specific `deserialize(from:)`.
private func generatePerCaseFieldWrapperStructs(
    for typeName: TokenSyntax,
    from cases: [EnumCaseInfo],
    expansion: some SerializationExpansion
) -> String {
    let casesWithAssociatedValues = cases.filter { $0.hasAssociatedValues }
    if casesWithAssociatedValues.isEmpty { return "" }

    let includesDeserialize = expansion.type != .serializationOnly
    let protocolName = expansion.fieldTypeProtocolName(forExpansionType: expansion.type)

    let perCaseFieldWrappers = casesWithAssociatedValues.map { enumCase -> String in
        let fieldsEnumName = "\(capitalizedCaseName(enumCase.name))Fields"

        let deserializeSection: String
        if includesDeserialize {
            let varDeclarations = enumCase.associatedValues.map {
                "var \($0.serializedName): \($0.typeName)?"
            }.joined(separator: "\n        ")

            let deserializeSwitchCases = enumCase.associatedValues.map {
                "case .\($0.serializedName): \($0.serializedName) = try deserializer.nextValue().deserialize(\($0.typeName).self)"
            }.joined(separator: "\n            ")

            let guardLetNames = enumCase.associatedValues.map { "let \($0.serializedName)" }.joined(separator: ", ")

            let args = enumCase.associatedValues.map { param -> String in
                if param.label != nil {
                    return "\(param.serializedName): \(param.serializedName)"
                } else {
                    return "\(param.serializedName)"
                }
            }.joined(separator: ", ")

            deserializeSection = """


                static func deserialize(from deserializer: consuming \(expansion.structDeserializerType)) throws(DeserializationError) -> \(typeName) {
                    \(varDeclarations)
                    while let _field = try deserializer.nextField(\(fieldsEnumName).self) {
                        switch _field.base {
                        \(deserializeSwitchCases)
                        }
                    }
                    try deserializer.finish()
                    guard \(guardLetNames) else {
                        throw .dataCorrupted(message: "Missing required fields")
                    }
                    return .\(enumCase.name)(\(args))
                }
            """
        } else {
            deserializeSection = ""
        }

        if expansion.type.requiresSerializationFieldLookup {
            return """
            struct \(fieldsEnumName): \(protocolName) {
                var base: Fields.\(fieldsEnumName)
                init(_ base: Fields.\(fieldsEnumName)) { self.base = base }

                @_transparent
                var staticString: StaticString {
                    base.staticString
                }

                @inline(__always)
                static func field(for key: UTF8Span) throws(DeserializationError) -> \(fieldsEnumName) {
                    .init(try Fields.\(fieldsEnumName).field(for: key, comparator: UTF8SpanComparator(key)))
                }\(deserializeSection)
            }
            """
        } else {
            return """
            struct \(fieldsEnumName): \(protocolName) {
                var base: Fields.\(fieldsEnumName)
                init(_ base: Fields.\(fieldsEnumName)) { self.base = base }

                @_transparent
                var staticString: StaticString {
                    base.staticString
                }\(deserializeSection)
            }
            """
        }
    }.joined(separator: "\n\n")
    return perCaseFieldWrappers
}

// MARK: - Enum Serializable Extension Generation

/// Capitalizes the first character of a string for use as an enum name
private func capitalizedCaseName(_ name: String) -> String {
    guard let first = name.first else { return name }
    return String(first).uppercased() + name.dropFirst()
}

func makeEnumSerializableExtension(
    for typeName: TokenSyntax,
    with cases: [EnumCaseInfo],
    expansion: some SerializationExpansion,
    peerInfo: PeerMacroInfo,
    in context: some MacroExpansionContext
) -> ExtensionDeclSyntax? {
    let switchCases: String
    if cases.isEmpty {
        // Empty enum - no cases to serialize
        switchCases = ""
    } else {
        switchCases = cases.map { enumCase -> String in
            if enumCase.associatedValues.isEmpty {
                let fieldRef = peerInfo.multiFormat
                    ? "\(expansion.fieldTypeName)(.\(enumCase.name))"
                    : "\(expansion.fieldTypeName).\(enumCase.name)"
                return "case .\(enumCase.name): try serializer.serializeEnumCase(\(fieldRef))"
            } else {
                let bindings = enumCase.associatedValues.map { "let \($0.serializedName)" }.joined(separator: ", ")
                let fieldsEnumName = "\(expansion.fieldTypeName).\(capitalizedCaseName(enumCase.name))Fields"
                let fieldRef = peerInfo.multiFormat
                    ? "\(expansion.fieldTypeName)(.\(enumCase.name))"
                    : "\(expansion.fieldTypeName).\(enumCase.name)"

                let serializeStatements = enumCase.associatedValues.map {
                    if peerInfo.multiFormat {
                        return "try valueSerializer.serialize(field: \(fieldsEnumName)(.\($0.serializedName)), value: \($0.serializedName))"
                    } else {
                        return "try valueSerializer.serialize(field: \(fieldsEnumName).\($0.serializedName), value: \($0.serializedName))"
                    }
                }.joined(separator: "\n    ")

                return """
                case .\(enumCase.name)(\(bindings)):
                    var valueSerializer = try serializer.beginEnumCase(\(fieldRef), associatedValueCount: \(enumCase.associatedValues.count))
                    \(serializeStatements)
                    try valueSerializer.finish()
                """
            }
        }.joined(separator: "\n")
    }

    let body: String
    if cases.isEmpty {
        body = ""
    } else {
        body = """
        switch self {
        \(switchCases)
        }
        """
    }

    let accessLevelPrefix = expansion.accessLevel.inlineDeclPrefix
    let extensionDecl: DeclSyntax
    if cases.isEmpty {
        extensionDecl = """
        extension \(typeName): \(raw: expansion.serializableProtocolName) {
            \(raw: accessLevelPrefix)func serialize(to serializer: consuming \(raw: expansion.serializerType)) throws(SerializationError) {
            }
        }
        """
    } else {
        // Two local overloads, one for each way to serialize the enum. Swift picks the more constrained one at compile time, so an
        // enum with a serializable raw value uses it, like `Codable` does, and any other enum uses the keyed form.
        let helper = context.makeUniqueName("serializeEnum")
        let indentedBody = indentingContinuationLines(of: body, by: 12)
        extensionDecl = """
        extension \(typeName): \(raw: expansion.serializableProtocolName) {
            \(raw: accessLevelPrefix)func serialize(to serializer: consuming \(raw: expansion.serializerType)) throws(SerializationError) {
                @_transparent
                func \(helper)<_EnumType: RawRepresentable>(_ value: borrowing _EnumType, to serializer: consuming \(raw: expansion.serializerType)) throws(SerializationError) where _EnumType.RawValue: \(raw: expansion.serializableProtocolName) {
                    try serializer.serialize(value.rawValue)
                }
                @_transparent
                func \(helper)<_EnumType: ~Copyable>(_ value: borrowing _EnumType, to serializer: consuming \(raw: expansion.serializerType)) throws(SerializationError) {
                    \(raw: indentedBody)
                }
                try \(helper)(self, to: serializer)
            }
        }
        """
    }

    return extensionDecl.as(ExtensionDeclSyntax.self)
}

/// Indents every line after the first by `width` spaces. `\(raw:)` interpolation inserts text verbatim, so a
/// multi-line `case` placed inside a `switch` needs its own lines indented to match where it lands.
private func indentingContinuationLines(of text: String, by width: Int) -> String {
    text.split(separator: "\n", omittingEmptySubsequences: false).joined(separator: "\n" + String(repeating: " ", count: width))
}

// MARK: - Enum Deserializable Extension Generation

func makeEnumDeserializableExtension(
    for typeName: TokenSyntax,
    with cases: [EnumCaseInfo],
    expansion: some SerializationExpansion,
    peerInfo: PeerMacroInfo,
    in context: some MacroExpansionContext
) -> [ExtensionDeclSyntax] {
    // Generate the main deserialize method
    let accessLevelPrefix = expansion.accessLevel.inlineDeclPrefix
    let mainDecl: DeclSyntax
    if cases.isEmpty {
        mainDecl = """
        extension \(typeName): \(raw: expansion.deserializableProtocolName) {
            \(raw: accessLevelPrefix)static func deserialize(from deserializer: consuming \(raw: expansion.deserializerType)) throws(DeserializationError) -> \(typeName) {
                throw .dataCorrupted(message: "Cannot deserialize empty enum")
            }
        }
        """
    } else {
        let switchExpr = peerInfo.multiFormat ? "enumCase.field.base" : "enumCase.field"

        // Cases with associated values delegate to per-case deserialize methods on nested field enums.
        // Cases without associated values just return the case directly.
        let caseDeserializeStatements = cases.map { enumCase -> String in
            if enumCase.hasAssociatedValues {
                let fieldsEnumName = "\(expansion.fieldTypeName).\(capitalizedCaseName(enumCase.name))Fields"
                return """
                case .\(enumCase.name):
                    result = try \(fieldsEnumName).deserialize(from: enumCase.associatedValues())
                """
            } else {
                return """
                case .\(enumCase.name):
                    try enumCase.associatedValues().finish()
                    result = .\(enumCase.name)
                """
            }
        }.joined(separator: "\n")
        let indentedCaseDeserializeStatements = indentingContinuationLines(of: caseDeserializeStatements, by: 12)

        // Two local overloads, one for each way to deserialize the enum. Swift picks the more constrained one at compile time, so an
        // enum with a deserializable raw value uses it, like `Codable` does, and any other enum uses the keyed form.
        let helper = context.makeUniqueName("deserializeEnum")
        mainDecl = """
        extension \(typeName): \(raw: expansion.deserializableProtocolName) {
            \(raw: accessLevelPrefix)static func deserialize(from deserializer: consuming \(raw: expansion.deserializerType)) throws(DeserializationError) -> \(typeName) {
                @_transparent
                func \(helper)<_EnumType: RawRepresentable>(_ type: _EnumType.Type, from deserializer: consuming \(raw: expansion.deserializerType)) throws(DeserializationError) -> _EnumType where _EnumType.RawValue: \(raw: expansion.deserializableProtocolName) {
                    let rawValue = try deserializer.deserialize(_EnumType.RawValue.self)
                    guard let result = _EnumType(rawValue: rawValue) else {
                        throw .dataCorrupted(message: "Invalid raw value \\(rawValue) for type \\(_EnumType.self)")
                    }
                    return result
                }
                @_transparent
                func \(helper)<_EnumType: ~Copyable>(_ type: _EnumType.Type, from deserializer: consuming \(raw: expansion.deserializerType)) throws(DeserializationError) -> \(typeName) {
                    var enumCase = try deserializer.beginEnumCase(\(raw: expansion.fieldTypeName).self)
                    let result: \(typeName)
                    switch \(raw: switchExpr) {
                    \(raw: indentedCaseDeserializeStatements)
                    }
                    try enumCase.finish()
                    return result
                }
                return try \(helper)(\(typeName).self, from: deserializer)
            }
        }
        """
    }

    if let mainExtDecl = mainDecl.as(ExtensionDeclSyntax.self) {
        return [mainExtDecl]
    }
    return []
}
