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
import SerializationJSON
#if canImport(FoundationEssentials)
import FoundationEssentials
#elseif FOUNDATION_FRAMEWORK
import Foundation
#endif

enum JSONPass { }

extension JSONPass {
    struct Test1: Codable, JSONSerializable, JSONDeserializable, Equatable {
        let glossary: Glossary

        static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
            return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                var glossary: Glossary?

                try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                    switch key {
                    case "glossary":
                        glossary = try valueDeserializer.deserialize(Glossary.self)
                    default:
                        break // Skip unknown fields
                    }
                    return false
                }

                guard let glossary = glossary else {
                    throw DeserializationError.keyNotFound("glossary")
                }

                return Test1(glossary: glossary)
            }
        }

        func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
            try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                try objectSerializer.serialize(key: "glossary", value: glossary)
            }
        }

        struct Glossary: Codable, JSONSerializable, JSONDeserializable, Equatable {
            let title: String
            let glossDiv: GlossDiv

            enum CodingKeys: String, CodingKey {
                case title
                case glossDiv = "GlossDiv"
            }

            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
                return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var title: String?
                    var glossDiv: GlossDiv?

                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "title":
                            title = try valueDeserializer.deserialize(String.self)
                        case "GlossDiv":
                            glossDiv = try valueDeserializer.deserialize(GlossDiv.self)
                        default:
                            break // Skip unknown fields
                        }
                        return false
                    }

                    guard let title = title else {
                        throw DeserializationError.keyNotFound("title")
                    }
                    guard let glossDiv = glossDiv else {
                        throw DeserializationError.keyNotFound("glossDiv")
                    }

                    return Glossary(title: title, glossDiv: glossDiv)
                }
            }

            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                    try objectSerializer.serialize(key: CodingKeys.title.stringValue, value: title)
                    try objectSerializer.serialize(key: CodingKeys.glossDiv.stringValue, value: glossDiv)
                }
            }
        }

        struct GlossDiv: Codable, JSONSerializable, JSONDeserializable, Equatable {
            let title: String
            let glossList: GlossList

            enum CodingKeys: String, CodingKey {
                case title
                case glossList = "GlossList"
            }

            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
                return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var title: String?
                    var glossList: GlossList?

                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "title":
                            title = try valueDeserializer.deserialize(String.self)
                        case "GlossList":
                            glossList = try valueDeserializer.deserialize(GlossList.self)
                        default:
                            break // Skip unknown fields
                        }
                        return false
                    }

                    guard let title = title else {
                        throw DeserializationError.keyNotFound("title")
                    }
                    guard let glossList = glossList else {
                        throw DeserializationError.keyNotFound("glossList")
                    }

                    return GlossDiv(title: title, glossList: glossList)
                }
            }

            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                    try objectSerializer.serialize(key: CodingKeys.title.stringValue, value: title)
                    try objectSerializer.serialize(key: CodingKeys.glossList.stringValue, value: glossList)
                }
            }
        }

        struct GlossList: Codable, JSONSerializable, JSONDeserializable, Equatable {
            let glossEntry: GlossEntry

            enum CodingKeys: String, CodingKey {
                case glossEntry = "GlossEntry"
            }

            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
                return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var glossEntry: GlossEntry?

                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "GlossEntry":
                            glossEntry = try valueDeserializer.deserialize(GlossEntry.self)
                        default:
                            break // Skip unknown fields
                        }
                        return false
                    }

                    guard let glossEntry = glossEntry else {
                        throw DeserializationError.keyNotFound("glossEntry")
                    }

                    return GlossList(glossEntry: glossEntry)
                }
            }

            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                    try objectSerializer.serialize(key: CodingKeys.glossEntry.stringValue, value: glossEntry)
                }
            }
        }

        struct GlossEntry: Codable, JSONSerializable, JSONDeserializable, Equatable {
            let id, sortAs, glossTerm, acronym: String
            let abbrev: String
            let glossDef: GlossDef
            let glossSee: String

            enum CodingKeys: String, CodingKey {
                case id = "ID"
                case sortAs = "SortAs"
                case glossTerm = "GlossTerm"
                case acronym = "Acronym"
                case abbrev = "Abbrev"
                case glossDef = "GlossDef"
                case glossSee = "GlossSee"
            }

            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
                return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var id: String?
                    var sortAs: String?
                    var glossTerm: String?
                    var acronym: String?
                    var abbrev: String?
                    var glossDef: GlossDef?
                    var glossSee: String?

                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "ID":
                            id = try valueDeserializer.deserialize(String.self)
                        case "SortAs":
                            sortAs = try valueDeserializer.deserialize(String.self)
                        case "GlossTerm":
                            glossTerm = try valueDeserializer.deserialize(String.self)
                        case "Acronym":
                            acronym = try valueDeserializer.deserialize(String.self)
                        case "Abbrev":
                            abbrev = try valueDeserializer.deserialize(String.self)
                        case "GlossDef":
                            glossDef = try valueDeserializer.deserialize(GlossDef.self)
                        case "GlossSee":
                            glossSee = try valueDeserializer.deserialize(String.self)
                        default:
                            break // Skip unknown fields
                        }
                        return false
                    }

                    guard let id = id else { throw DeserializationError.keyNotFound("id") }
                    guard let sortAs = sortAs else { throw DeserializationError.keyNotFound("sortAs") }
                    guard let glossTerm = glossTerm else { throw DeserializationError.keyNotFound("glossTerm") }
                    guard let acronym = acronym else { throw DeserializationError.keyNotFound("acronym") }
                    guard let abbrev = abbrev else { throw DeserializationError.keyNotFound("abbrev") }
                    guard let glossDef = glossDef else { throw DeserializationError.keyNotFound("glossDef") }
                    guard let glossSee = glossSee else { throw DeserializationError.keyNotFound("glossSee") }

                    return GlossEntry(id: id, sortAs: sortAs, glossTerm: glossTerm, acronym: acronym, abbrev: abbrev, glossDef: glossDef, glossSee: glossSee)
                }
            }

            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                    try objectSerializer.serialize(key: CodingKeys.id.stringValue, value: id)
                    try objectSerializer.serialize(key: CodingKeys.sortAs.stringValue, value: sortAs)
                    try objectSerializer.serialize(key: CodingKeys.glossTerm.stringValue, value: glossTerm)
                    try objectSerializer.serialize(key: CodingKeys.acronym.stringValue, value: acronym)
                    try objectSerializer.serialize(key: CodingKeys.abbrev.stringValue, value: abbrev)
                    try objectSerializer.serialize(key: CodingKeys.glossDef.stringValue, value: glossDef)
                    try objectSerializer.serialize(key: CodingKeys.glossSee.stringValue, value: glossSee)
                }
            }
        }

        struct GlossDef: Codable, JSONSerializable, JSONDeserializable, Equatable {
            let para: String
            let glossSeeAlso: [String]

            enum CodingKeys: String, CodingKey {
                case para
                case glossSeeAlso = "GlossSeeAlso"
            }

            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
                return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var para: String?
                    var glossSeeAlso: [String]?

                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "para":
                            para = try valueDeserializer.deserialize(String.self)
                        case "GlossSeeAlso":
                            glossSeeAlso = try valueDeserializer.deserialize([String].self)
                        default:
                            break // Skip unknown fields
                        }
                        return false
                    }

                    guard let para = para else {
                        throw DeserializationError.keyNotFound("para")
                    }
                    guard let glossSeeAlso = glossSeeAlso else {
                        throw DeserializationError.keyNotFound("glossSeeAlso")
                    }

                    return GlossDef(para: para, glossSeeAlso: glossSeeAlso)
                }
            }

            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                    try objectSerializer.serialize(key: CodingKeys.para.stringValue, value: para)
                    try objectSerializer.serialize(key: CodingKeys.glossSeeAlso.stringValue, value: glossSeeAlso)
                }
            }
        }
    }
}

extension JSONPass {
    struct Test2: Codable, JSONSerializable, JSONDeserializable, Equatable {
        let menu: Menu

        static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
            return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                var menu: Menu?

                try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                    switch key {
                    case "menu":
                        menu = try valueDeserializer.deserialize(Menu.self)
                    default:
                        break // Skip unknown fields
                    }
                    return false
                }

                guard let menu = menu else {
                    throw DeserializationError.keyNotFound("menu")
                }

                return Test2(menu: menu)
            }
        }

        func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
            try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                try objectSerializer.serialize(key: "menu", value: menu)
            }
        }

        struct Menu: Codable, JSONSerializable, JSONDeserializable, Equatable {
            let id, value: String
            let popup: Popup

            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
                return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var id: String?
                    var value: String?
                    var popup: Popup?

                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "id":
                            id = try valueDeserializer.deserialize(String.self)
                        case "value":
                            value = try valueDeserializer.deserialize(String.self)
                        case "popup":
                            popup = try valueDeserializer.deserialize(Popup.self)
                        default:
                            break // Skip unknown fields
                        }
                        return false
                    }

                    guard let id = id else {
                        throw DeserializationError.keyNotFound("id")
                    }
                    guard let value = value else {
                        throw DeserializationError.keyNotFound("value")
                    }
                    guard let popup = popup else {
                        throw DeserializationError.keyNotFound("popup")
                    }

                    return Menu(id: id, value: value, popup: popup)
                }
            }

            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                    try objectSerializer.serialize(key: "id", value: id)
                    try objectSerializer.serialize(key: "value", value: value)
                    try objectSerializer.serialize(key: "popup", value: popup)
                }
            }
        }

        struct Popup: Codable, JSONSerializable, JSONDeserializable, Equatable {
            let menuitem: [Menuitem]

            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
                return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var menuitem: [Menuitem]?

                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "menuitem":
                            menuitem = try valueDeserializer.deserialize([Menuitem].self)
                        default:
                            break // Skip unknown fields
                        }
                        return false
                    }

                    guard let menuitem = menuitem else {
                        throw DeserializationError.keyNotFound("menuitem")
                    }

                    return Popup(menuitem: menuitem)
                }
            }

            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                    try objectSerializer.serialize(key: "menuitem", value: menuitem)
                }
            }
        }

        struct Menuitem: Codable, JSONSerializable, JSONDeserializable, Equatable {
            let value, onclick: String

            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
                return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var value: String?
                    var onclick: String?

                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "value":
                            value = try valueDeserializer.deserialize(String.self)
                        case "onclick":
                            onclick = try valueDeserializer.deserialize(String.self)
                        default:
                            break // Skip unknown fields
                        }
                        return false
                    }

                    guard let value = value else {
                        throw DeserializationError.keyNotFound("value")
                    }
                    guard let onclick = onclick else {
                        throw DeserializationError.keyNotFound("onclick")
                    }

                    return Menuitem(value: value, onclick: onclick)
                }
            }

            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                    try objectSerializer.serialize(key: "value", value: value)
                    try objectSerializer.serialize(key: "onclick", value: onclick)
                }
            }
        }
    }
}

extension JSONPass {
    struct Test3: Codable, JSONSerializable, JSONDeserializable, Equatable {
        let widget: Widget

        static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
            return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                var widget: Widget?

                try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                    switch key {
                    case "widget":
                        widget = try valueDeserializer.deserialize(Widget.self)
                    default:
                        break // Skip unknown fields
                    }
                    return false
                }

                guard let widget = widget else {
                    throw DeserializationError.keyNotFound("widget")
                }

                return Test3(widget: widget)
            }
        }

        func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
            try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                try objectSerializer.serialize(key: "widget", value: widget)
            }
        }

        struct Widget: Codable, JSONSerializable, JSONDeserializable, Equatable {
            let debug: String
            let window: Window
            let image: Image
            let text: Text

            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
                return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var debug: String?
                    var window: Window?
                    var image: Image?
                    var text: Text?

                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "debug":
                            debug = try valueDeserializer.deserialize(String.self)
                        case "window":
                            window = try valueDeserializer.deserialize(Window.self)
                        case "image":
                            image = try valueDeserializer.deserialize(Image.self)
                        case "text":
                            text = try valueDeserializer.deserialize(Text.self)
                        default:
                            break // Skip unknown fields
                        }
                        return false
                    }

                    guard let debug = debug else { throw DeserializationError.keyNotFound("debug") }
                    guard let window = window else { throw DeserializationError.keyNotFound("window") }
                    guard let image = image else { throw DeserializationError.keyNotFound("image") }
                    guard let text = text else { throw DeserializationError.keyNotFound("text") }

                    return Widget(debug: debug, window: window, image: image, text: text)
                }
            }

            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                    try objectSerializer.serialize(key: "debug", value: debug)
                    try objectSerializer.serialize(key: "window", value: window)
                    try objectSerializer.serialize(key: "image", value: image)
                    try objectSerializer.serialize(key: "text", value: text)
                }
            }
        }

        struct Image: Codable, JSONSerializable, JSONDeserializable, Equatable {
            let src, name: String
            let hOffset, vOffset: Int
            let alignment: String

            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
                return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var src: String?
                    var name: String?
                    var hOffset: Int?
                    var vOffset: Int?
                    var alignment: String?

                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "src":
                            src = try valueDeserializer.deserialize(String.self)
                        case "name":
                            name = try valueDeserializer.deserialize(String.self)
                        case "hOffset":
                            hOffset = try valueDeserializer.deserialize(Int.self)
                        case "vOffset":
                            vOffset = try valueDeserializer.deserialize(Int.self)
                        case "alignment":
                            alignment = try valueDeserializer.deserialize(String.self)
                        default:
                            break // Skip unknown fields
                        }
                        return false
                    }

                    guard let src = src else { throw DeserializationError.keyNotFound("src") }
                    guard let name = name else { throw DeserializationError.keyNotFound("name") }
                    guard let hOffset = hOffset else { throw DeserializationError.keyNotFound("hOffset") }
                    guard let vOffset = vOffset else { throw DeserializationError.keyNotFound("vOffset") }
                    guard let alignment = alignment else { throw DeserializationError.keyNotFound("alignment") }

                    return Image(src: src, name: name, hOffset: hOffset, vOffset: vOffset, alignment: alignment)
                }
            }

            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                    try objectSerializer.serialize(key: "src", value: src)
                    try objectSerializer.serialize(key: "name", value: name)
                    try objectSerializer.serialize(key: "hOffset", value: hOffset)
                    try objectSerializer.serialize(key: "vOffset", value: vOffset)
                    try objectSerializer.serialize(key: "alignment", value: alignment)
                }
            }
        }

        struct Text: Codable, JSONSerializable, JSONDeserializable, Equatable {
            let data: String
            let size: Int
            let style, name: String
            let hOffset, vOffset: Int
            let alignment, onMouseUp: String

            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
                return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var data: String?
                    var size: Int?
                    var style: String?
                    var name: String?
                    var hOffset: Int?
                    var vOffset: Int?
                    var alignment: String?
                    var onMouseUp: String?

                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "data":
                            data = try valueDeserializer.deserialize(String.self)
                        case "size":
                            size = try valueDeserializer.deserialize(Int.self)
                        case "style":
                            style = try valueDeserializer.deserialize(String.self)
                        case "name":
                            name = try valueDeserializer.deserialize(String.self)
                        case "hOffset":
                            hOffset = try valueDeserializer.deserialize(Int.self)
                        case "vOffset":
                            vOffset = try valueDeserializer.deserialize(Int.self)
                        case "alignment":
                            alignment = try valueDeserializer.deserialize(String.self)
                        case "onMouseUp":
                            onMouseUp = try valueDeserializer.deserialize(String.self)
                        default:
                            break // Skip unknown fields
                        }
                        return false
                    }

                    guard let data = data else { throw DeserializationError.keyNotFound("data") }
                    guard let size = size else { throw DeserializationError.keyNotFound("size") }
                    guard let style = style else { throw DeserializationError.keyNotFound("style") }
                    guard let name = name else { throw DeserializationError.keyNotFound("name") }
                    guard let hOffset = hOffset else { throw DeserializationError.keyNotFound("hOffset") }
                    guard let vOffset = vOffset else { throw DeserializationError.keyNotFound("vOffset") }
                    guard let alignment = alignment else { throw DeserializationError.keyNotFound("alignment") }
                    guard let onMouseUp = onMouseUp else { throw DeserializationError.keyNotFound("onMouseUp") }

                    return Text(data: data, size: size, style: style, name: name, hOffset: hOffset, vOffset: vOffset, alignment: alignment, onMouseUp: onMouseUp)
                }
            }

            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                    try objectSerializer.serialize(key: "data", value: data)
                    try objectSerializer.serialize(key: "size", value: size)
                    try objectSerializer.serialize(key: "style", value: style)
                    try objectSerializer.serialize(key: "name", value: name)
                    try objectSerializer.serialize(key: "hOffset", value: hOffset)
                    try objectSerializer.serialize(key: "vOffset", value: vOffset)
                    try objectSerializer.serialize(key: "alignment", value: alignment)
                    try objectSerializer.serialize(key: "onMouseUp", value: onMouseUp)
                }
            }
        }

        struct Window: Codable, JSONSerializable, JSONDeserializable, Equatable {
            let title, name: String
            let width, height: Int

            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
                return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var title: String?
                    var name: String?
                    var width: Int?
                    var height: Int?

                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "title":
                            title = try valueDeserializer.deserialize(String.self)
                        case "name":
                            name = try valueDeserializer.deserialize(String.self)
                        case "width":
                            width = try valueDeserializer.deserialize(Int.self)
                        case "height":
                            height = try valueDeserializer.deserialize(Int.self)
                        default:
                            break // Skip unknown fields
                        }
                        return false
                    }

                    guard let title = title else { throw DeserializationError.keyNotFound("title") }
                    guard let name = name else { throw DeserializationError.keyNotFound("name") }
                    guard let width = width else { throw DeserializationError.keyNotFound("width") }
                    guard let height = height else { throw DeserializationError.keyNotFound("height") }

                    return Window(title: title, name: name, width: width, height: height)
                }
            }

            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                    try objectSerializer.serialize(key: "title", value: title)
                    try objectSerializer.serialize(key: "name", value: name)
                    try objectSerializer.serialize(key: "width", value: width)
                    try objectSerializer.serialize(key: "height", value: height)
                }
            }
        }
    }
}

extension JSONPass {
    struct Test4: Codable, JSONSerializable, JSONDeserializable, Equatable {
        let webApp: WebApp

        enum CodingKeys: String, CodingKey {
            case webApp = "web-app"
        }

        static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
            return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                var webApp: WebApp?

                try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                    switch key {
                    case "web-app":
                        webApp = try valueDeserializer.deserialize(WebApp.self)
                    default:
                        break // Skip unknown fields
                    }
                    return false
                }

                guard let webApp = webApp else {
                    throw DeserializationError.keyNotFound("webApp")
                }

                return Test4(webApp: webApp)
            }
        }

        func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
            try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                try objectSerializer.serialize(key: CodingKeys.webApp.stringValue, value: webApp)
            }
        }

        struct WebApp: Codable, JSONSerializable, JSONDeserializable, Equatable {
            let servlet: [Servlet]
            let servletMapping: ServletMapping
            let taglib: Taglib

            enum CodingKeys: String, CodingKey {
                case servlet
                case servletMapping = "servlet-mapping"
                case taglib
            }

            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
                return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var servlet: [Servlet]?
                    var servletMapping: ServletMapping?
                    var taglib: Taglib?

                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "servlet":
                            servlet = try valueDeserializer.deserialize([Servlet].self)
                        case "servlet-mapping":
                            servletMapping = try valueDeserializer.deserialize(ServletMapping.self)
                        case "taglib":
                            taglib = try valueDeserializer.deserialize(Taglib.self)
                        default:
                            break // Skip unknown fields
                        }
                        return false
                    }

                    guard let servlet = servlet else { throw DeserializationError.keyNotFound("servlet") }
                    guard let servletMapping = servletMapping else { throw DeserializationError.keyNotFound("servletMapping") }
                    guard let taglib = taglib else { throw DeserializationError.keyNotFound("taglib") }

                    return WebApp(servlet: servlet, servletMapping: servletMapping, taglib: taglib)
                }
            }

            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                    try objectSerializer.serialize(key: CodingKeys.servlet.stringValue, value: servlet)
                    try objectSerializer.serialize(key: CodingKeys.servletMapping.stringValue, value: servletMapping)
                    try objectSerializer.serialize(key: CodingKeys.taglib.stringValue, value: taglib)
                }
            }
        }

        struct Servlet: Codable, JSONSerializable, JSONDeserializable, Equatable {
            let servletName, servletClass: String
            let initParam: InitParam?

            enum CodingKeys: String, CodingKey {
                case servletName = "servlet-name"
                case servletClass = "servlet-class"
                case initParam = "init-param"
            }

            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
                return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var servletName: String?
                    var servletClass: String?
                    var initParam: InitParam?

                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "servlet-name":
                            servletName = try valueDeserializer.deserialize(String.self)
                        case "servlet-class":
                            servletClass = try valueDeserializer.deserialize(String.self)
                        case "init-param":
                            initParam = try valueDeserializer.deserialize(InitParam.self)
                        default:
                            break // Skip unknown fields
                        }
                        return false
                    }

                    guard let servletName = servletName else { throw DeserializationError.keyNotFound("servletName") }
                    guard let servletClass = servletClass else { throw DeserializationError.keyNotFound("servletClass") }

                    return Servlet(servletName: servletName, servletClass: servletClass, initParam: initParam)
                }
            }

            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                    try objectSerializer.serialize(key: CodingKeys.servletName.stringValue, value: servletName)
                    try objectSerializer.serialize(key: CodingKeys.servletClass.stringValue, value: servletClass)
                    if let initParam = initParam {
                        try objectSerializer.serialize(key: CodingKeys.initParam.stringValue, value: initParam)
                    }
                }
            }
        }

        struct InitParam: Codable, JSONSerializable, JSONDeserializable, Equatable {
            let configGlossaryInstallationAt, configGlossaryAdminEmail, configGlossaryPoweredBy, configGlossaryPoweredByIcon: String?
            let configGlossaryStaticPath, templateProcessorClass, templateLoaderClass, templatePath: String?
            let templateOverridePath, defaultListTemplate, defaultFileTemplate: String?
            let useJSP: Bool?
            let jspListTemplate, jspFileTemplate: String?
            let cachePackageTagsTrack, cachePackageTagsStore, cachePackageTagsRefresh, cacheTemplatesTrack: Int?
            let cacheTemplatesStore, cacheTemplatesRefresh, cachePagesTrack, cachePagesStore: Int?
            let cachePagesRefresh, cachePagesDirtyRead: Int?
            let searchEngineListTemplate, searchEngineFileTemplate, searchEngineRobotsDB: String?
            let useDataStore: Bool?
            let dataStoreClass, redirectionClass, dataStoreName, dataStoreDriver: String?
            let dataStoreURL, dataStoreUser, dataStorePassword, dataStoreTestQuery: String?
            let dataStoreLogFile: String?
            let dataStoreInitConns, dataStoreMaxConns, dataStoreConnUsageLimit: Int?
            let dataStoreLogLevel: String?
            let maxURLLength: Int?
            let mailHost, mailHostOverride: String?
            let log: Int?
            let logLocation, logMaxSize: String?
            let dataLog: Int?
            let dataLogLocation, dataLogMaxSize, removePageCache, removeTemplateCache: String?
            let fileTransferFolder: String?
            let lookInContext, adminGroupID: Int?
            let betaServer: Bool?

            enum CodingKeys: String, CodingKey {
                case configGlossaryInstallationAt
                case configGlossaryAdminEmail
                case configGlossaryPoweredBy
                case configGlossaryPoweredByIcon
                case configGlossaryStaticPath
                case templateProcessorClass, templateLoaderClass, templatePath, templateOverridePath, defaultListTemplate, defaultFileTemplate, useJSP, jspListTemplate, jspFileTemplate, cachePackageTagsTrack, cachePackageTagsStore, cachePackageTagsRefresh, cacheTemplatesTrack, cacheTemplatesStore, cacheTemplatesRefresh, cachePagesTrack, cachePagesStore, cachePagesRefresh, cachePagesDirtyRead, searchEngineListTemplate, searchEngineFileTemplate
                case searchEngineRobotsDB
                case useDataStore, dataStoreClass, redirectionClass, dataStoreName, dataStoreDriver
                case dataStoreURL
                case dataStoreUser, dataStorePassword, dataStoreTestQuery, dataStoreLogFile, dataStoreInitConns, dataStoreMaxConns, dataStoreConnUsageLimit, dataStoreLogLevel
                case maxURLLength
                case mailHost, mailHostOverride, log, logLocation, logMaxSize, dataLog, dataLogLocation, dataLogMaxSize, removePageCache, removeTemplateCache, fileTransferFolder, lookInContext, adminGroupID, betaServer
            }

            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
                return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var configGlossaryInstallationAt: String?
                    var configGlossaryAdminEmail: String?
                    var configGlossaryPoweredBy: String?
                    var configGlossaryPoweredByIcon: String?
                    var configGlossaryStaticPath: String?
                    var templateProcessorClass: String?
                    var templateLoaderClass: String?
                    var templatePath: String?
                    var templateOverridePath: String?
                    var defaultListTemplate: String?
                    var defaultFileTemplate: String?
                    var useJSP: Bool?
                    var jspListTemplate: String?
                    var jspFileTemplate: String?
                    var cachePackageTagsTrack: Int?
                    var cachePackageTagsStore: Int?
                    var cachePackageTagsRefresh: Int?
                    var cacheTemplatesTrack: Int?
                    var cacheTemplatesStore: Int?
                    var cacheTemplatesRefresh: Int?
                    var cachePagesTrack: Int?
                    var cachePagesStore: Int?
                    var cachePagesRefresh: Int?
                    var cachePagesDirtyRead: Int?
                    var searchEngineListTemplate: String?
                    var searchEngineFileTemplate: String?
                    var searchEngineRobotsDB: String?
                    var useDataStore: Bool?
                    var dataStoreClass: String?
                    var redirectionClass: String?
                    var dataStoreName: String?
                    var dataStoreDriver: String?
                    var dataStoreURL: String?
                    var dataStoreUser: String?
                    var dataStorePassword: String?
                    var dataStoreTestQuery: String?
                    var dataStoreLogFile: String?
                    var dataStoreInitConns: Int?
                    var dataStoreMaxConns: Int?
                    var dataStoreConnUsageLimit: Int?
                    var dataStoreLogLevel: String?
                    var maxURLLength: Int?
                    var mailHost: String?
                    var mailHostOverride: String?
                    var log: Int?
                    var logLocation: String?
                    var logMaxSize: String?
                    var dataLog: Int?
                    var dataLogLocation: String?
                    var dataLogMaxSize: String?
                    var removePageCache: String?
                    var removeTemplateCache: String?
                    var fileTransferFolder: String?
                    var lookInContext: Int?
                    var adminGroupID: Int?
                    var betaServer: Bool?

                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "configGlossaryInstallationAt":
                            configGlossaryInstallationAt = try valueDeserializer.deserialize(String.self)
                        case "configGlossaryAdminEmail":
                            configGlossaryAdminEmail = try valueDeserializer.deserialize(String.self)
                        case "configGlossaryPoweredBy":
                            configGlossaryPoweredBy = try valueDeserializer.deserialize(String.self)
                        case "configGlossaryPoweredByIcon":
                            configGlossaryPoweredByIcon = try valueDeserializer.deserialize(String.self)
                        case "configGlossaryStaticPath":
                            configGlossaryStaticPath = try valueDeserializer.deserialize(String.self)
                        case "templateProcessorClass":
                            templateProcessorClass = try valueDeserializer.deserialize(String.self)
                        case "templateLoaderClass":
                            templateLoaderClass = try valueDeserializer.deserialize(String.self)
                        case "templatePath":
                            templatePath = try valueDeserializer.deserialize(String.self)
                        case "templateOverridePath":
                            templateOverridePath = try valueDeserializer.deserialize(String.self)
                        case "defaultListTemplate":
                            defaultListTemplate = try valueDeserializer.deserialize(String.self)
                        case "defaultFileTemplate":
                            defaultFileTemplate = try valueDeserializer.deserialize(String.self)
                        case "useJSP":
                            useJSP = try valueDeserializer.deserialize(Bool.self)
                        case "jspListTemplate":
                            jspListTemplate = try valueDeserializer.deserialize(String.self)
                        case "jspFileTemplate":
                            jspFileTemplate = try valueDeserializer.deserialize(String.self)
                        case "cachePackageTagsTrack":
                            cachePackageTagsTrack = try valueDeserializer.deserialize(Int.self)
                        case "cachePackageTagsStore":
                            cachePackageTagsStore = try valueDeserializer.deserialize(Int.self)
                        case "cachePackageTagsRefresh":
                            cachePackageTagsRefresh = try valueDeserializer.deserialize(Int.self)
                        case "cacheTemplatesTrack":
                            cacheTemplatesTrack = try valueDeserializer.deserialize(Int.self)
                        case "cacheTemplatesStore":
                            cacheTemplatesStore = try valueDeserializer.deserialize(Int.self)
                        case "cacheTemplatesRefresh":
                            cacheTemplatesRefresh = try valueDeserializer.deserialize(Int.self)
                        case "cachePagesTrack":
                            cachePagesTrack = try valueDeserializer.deserialize(Int.self)
                        case "cachePagesStore":
                            cachePagesStore = try valueDeserializer.deserialize(Int.self)
                        case "cachePagesRefresh":
                            cachePagesRefresh = try valueDeserializer.deserialize(Int.self)
                        case "cachePagesDirtyRead":
                            cachePagesDirtyRead = try valueDeserializer.deserialize(Int.self)
                        case "searchEngineListTemplate":
                            searchEngineListTemplate = try valueDeserializer.deserialize(String.self)
                        case "searchEngineFileTemplate":
                            searchEngineFileTemplate = try valueDeserializer.deserialize(String.self)
                        case "searchEngineRobotsDB":
                            searchEngineRobotsDB = try valueDeserializer.deserialize(String.self)
                        case "useDataStore":
                            useDataStore = try valueDeserializer.deserialize(Bool.self)
                        case "dataStoreClass":
                            dataStoreClass = try valueDeserializer.deserialize(String.self)
                        case "redirectionClass":
                            redirectionClass = try valueDeserializer.deserialize(String.self)
                        case "dataStoreName":
                            dataStoreName = try valueDeserializer.deserialize(String.self)
                        case "dataStoreDriver":
                            dataStoreDriver = try valueDeserializer.deserialize(String.self)
                        case "dataStoreURL":
                            dataStoreURL = try valueDeserializer.deserialize(String.self)
                        case "dataStoreUser":
                            dataStoreUser = try valueDeserializer.deserialize(String.self)
                        case "dataStorePassword":
                            dataStorePassword = try valueDeserializer.deserialize(String.self)
                        case "dataStoreTestQuery":
                            dataStoreTestQuery = try valueDeserializer.deserialize(String.self)
                        case "dataStoreLogFile":
                            dataStoreLogFile = try valueDeserializer.deserialize(String.self)
                        case "dataStoreInitConns":
                            dataStoreInitConns = try valueDeserializer.deserialize(Int.self)
                        case "dataStoreMaxConns":
                            dataStoreMaxConns = try valueDeserializer.deserialize(Int.self)
                        case "dataStoreConnUsageLimit":
                            dataStoreConnUsageLimit = try valueDeserializer.deserialize(Int.self)
                        case "dataStoreLogLevel":
                            dataStoreLogLevel = try valueDeserializer.deserialize(String.self)
                        case "maxURLLength":
                            maxURLLength = try valueDeserializer.deserialize(Int.self)
                        case "mailHost":
                            mailHost = try valueDeserializer.deserialize(String.self)
                        case "mailHostOverride":
                            mailHostOverride = try valueDeserializer.deserialize(String.self)
                        case "log":
                            log = try valueDeserializer.deserialize(Int.self)
                        case "logLocation":
                            logLocation = try valueDeserializer.deserialize(String.self)
                        case "logMaxSize":
                            logMaxSize = try valueDeserializer.deserialize(String.self)
                        case "dataLog":
                            dataLog = try valueDeserializer.deserialize(Int.self)
                        case "dataLogLocation":
                            dataLogLocation = try valueDeserializer.deserialize(String.self)
                        case "dataLogMaxSize":
                            dataLogMaxSize = try valueDeserializer.deserialize(String.self)
                        case "removePageCache":
                            removePageCache = try valueDeserializer.deserialize(String.self)
                        case "removeTemplateCache":
                            removeTemplateCache = try valueDeserializer.deserialize(String.self)
                        case "fileTransferFolder":
                            fileTransferFolder = try valueDeserializer.deserialize(String.self)
                        case "lookInContext":
                            lookInContext = try valueDeserializer.deserialize(Int.self)
                        case "adminGroupID":
                            adminGroupID = try valueDeserializer.deserialize(Int.self)
                        case "betaServer":
                            betaServer = try valueDeserializer.deserialize(Bool.self)
                        default:
                            break // Skip unknown fields
                        }
                        return false
                    }

                    return InitParam(
                        configGlossaryInstallationAt: configGlossaryInstallationAt,
                        configGlossaryAdminEmail: configGlossaryAdminEmail,
                        configGlossaryPoweredBy: configGlossaryPoweredBy,
                        configGlossaryPoweredByIcon: configGlossaryPoweredByIcon,
                        configGlossaryStaticPath: configGlossaryStaticPath,
                        templateProcessorClass: templateProcessorClass,
                        templateLoaderClass: templateLoaderClass,
                        templatePath: templatePath,
                        templateOverridePath: templateOverridePath,
                        defaultListTemplate: defaultListTemplate,
                        defaultFileTemplate: defaultFileTemplate,
                        useJSP: useJSP,
                        jspListTemplate: jspListTemplate,
                        jspFileTemplate: jspFileTemplate,
                        cachePackageTagsTrack: cachePackageTagsTrack,
                        cachePackageTagsStore: cachePackageTagsStore,
                        cachePackageTagsRefresh: cachePackageTagsRefresh,
                        cacheTemplatesTrack: cacheTemplatesTrack,
                        cacheTemplatesStore: cacheTemplatesStore,
                        cacheTemplatesRefresh: cacheTemplatesRefresh,
                        cachePagesTrack: cachePagesTrack,
                        cachePagesStore: cachePagesStore,
                        cachePagesRefresh: cachePagesRefresh,
                        cachePagesDirtyRead: cachePagesDirtyRead,
                        searchEngineListTemplate: searchEngineListTemplate,
                        searchEngineFileTemplate: searchEngineFileTemplate,
                        searchEngineRobotsDB: searchEngineRobotsDB,
                        useDataStore: useDataStore,
                        dataStoreClass: dataStoreClass,
                        redirectionClass: redirectionClass,
                        dataStoreName: dataStoreName,
                        dataStoreDriver: dataStoreDriver,
                        dataStoreURL: dataStoreURL,
                        dataStoreUser: dataStoreUser,
                        dataStorePassword: dataStorePassword,
                        dataStoreTestQuery: dataStoreTestQuery,
                        dataStoreLogFile: dataStoreLogFile,
                        dataStoreInitConns: dataStoreInitConns,
                        dataStoreMaxConns: dataStoreMaxConns,
                        dataStoreConnUsageLimit: dataStoreConnUsageLimit,
                        dataStoreLogLevel: dataStoreLogLevel,
                        maxURLLength: maxURLLength,
                        mailHost: mailHost,
                        mailHostOverride: mailHostOverride,
                        log: log,
                        logLocation: logLocation,
                        logMaxSize: logMaxSize,
                        dataLog: dataLog,
                        dataLogLocation: dataLogLocation,
                        dataLogMaxSize: dataLogMaxSize,
                        removePageCache: removePageCache,
                        removeTemplateCache: removeTemplateCache,
                        fileTransferFolder: fileTransferFolder,
                        lookInContext: lookInContext,
                        adminGroupID: adminGroupID,
                        betaServer: betaServer
                    )
                }
            }

            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                    if let configGlossaryInstallationAt = configGlossaryInstallationAt {
                        try objectSerializer.serialize(key: "configGlossaryInstallationAt", value: configGlossaryInstallationAt)
                    }
                    if let configGlossaryAdminEmail = configGlossaryAdminEmail {
                        try objectSerializer.serialize(key: "configGlossaryAdminEmail", value: configGlossaryAdminEmail)
                    }
                    if let configGlossaryPoweredBy = configGlossaryPoweredBy {
                        try objectSerializer.serialize(key: "configGlossaryPoweredBy", value: configGlossaryPoweredBy)
                    }
                    if let configGlossaryPoweredByIcon = configGlossaryPoweredByIcon {
                        try objectSerializer.serialize(key: "configGlossaryPoweredByIcon", value: configGlossaryPoweredByIcon)
                    }
                    if let configGlossaryStaticPath = configGlossaryStaticPath {
                        try objectSerializer.serialize(key: "configGlossaryStaticPath", value: configGlossaryStaticPath)
                    }
                    if let templateProcessorClass = templateProcessorClass {
                        try objectSerializer.serialize(key: "templateProcessorClass", value: templateProcessorClass)
                    }
                    if let templateLoaderClass = templateLoaderClass {
                        try objectSerializer.serialize(key: "templateLoaderClass", value: templateLoaderClass)
                    }
                    if let templatePath = templatePath {
                        try objectSerializer.serialize(key: "templatePath", value: templatePath)
                    }
                    if let templateOverridePath = templateOverridePath {
                        try objectSerializer.serialize(key: "templateOverridePath", value: templateOverridePath)
                    }
                    if let defaultListTemplate = defaultListTemplate {
                        try objectSerializer.serialize(key: "defaultListTemplate", value: defaultListTemplate)
                    }
                    if let defaultFileTemplate = defaultFileTemplate {
                        try objectSerializer.serialize(key: "defaultFileTemplate", value: defaultFileTemplate)
                    }
                    if let useJSP = useJSP {
                        try objectSerializer.serialize(key: "useJSP", value: useJSP)
                    }
                    if let jspListTemplate = jspListTemplate {
                        try objectSerializer.serialize(key: "jspListTemplate", value: jspListTemplate)
                    }
                    if let jspFileTemplate = jspFileTemplate {
                        try objectSerializer.serialize(key: "jspFileTemplate", value: jspFileTemplate)
                    }
                    if let cachePackageTagsTrack = cachePackageTagsTrack {
                        try objectSerializer.serialize(key: "cachePackageTagsTrack", value: cachePackageTagsTrack)
                    }
                    if let cachePackageTagsStore = cachePackageTagsStore {
                        try objectSerializer.serialize(key: "cachePackageTagsStore", value: cachePackageTagsStore)
                    }
                    if let cachePackageTagsRefresh = cachePackageTagsRefresh {
                        try objectSerializer.serialize(key: "cachePackageTagsRefresh", value: cachePackageTagsRefresh)
                    }
                    if let cacheTemplatesTrack = cacheTemplatesTrack {
                        try objectSerializer.serialize(key: "cacheTemplatesTrack", value: cacheTemplatesTrack)
                    }
                    if let cacheTemplatesStore = cacheTemplatesStore {
                        try objectSerializer.serialize(key: "cacheTemplatesStore", value: cacheTemplatesStore)
                    }
                    if let cacheTemplatesRefresh = cacheTemplatesRefresh {
                        try objectSerializer.serialize(key: "cacheTemplatesRefresh", value: cacheTemplatesRefresh)
                    }
                    if let cachePagesTrack = cachePagesTrack {
                        try objectSerializer.serialize(key: "cachePagesTrack", value: cachePagesTrack)
                    }
                    if let cachePagesStore = cachePagesStore {
                        try objectSerializer.serialize(key: "cachePagesStore", value: cachePagesStore)
                    }
                    if let cachePagesRefresh = cachePagesRefresh {
                        try objectSerializer.serialize(key: "cachePagesRefresh", value: cachePagesRefresh)
                    }
                    if let cachePagesDirtyRead = cachePagesDirtyRead {
                        try objectSerializer.serialize(key: "cachePagesDirtyRead", value: cachePagesDirtyRead)
                    }
                    if let searchEngineListTemplate = searchEngineListTemplate {
                        try objectSerializer.serialize(key: "searchEngineListTemplate", value: searchEngineListTemplate)
                    }
                    if let searchEngineFileTemplate = searchEngineFileTemplate {
                        try objectSerializer.serialize(key: "searchEngineFileTemplate", value: searchEngineFileTemplate)
                    }
                    if let searchEngineRobotsDB = searchEngineRobotsDB {
                        try objectSerializer.serialize(key: "searchEngineRobotsDB", value: searchEngineRobotsDB)
                    }
                    if let useDataStore = useDataStore {
                        try objectSerializer.serialize(key: "useDataStore", value: useDataStore)
                    }
                    if let dataStoreClass = dataStoreClass {
                        try objectSerializer.serialize(key: "dataStoreClass", value: dataStoreClass)
                    }
                    if let redirectionClass = redirectionClass {
                        try objectSerializer.serialize(key: "redirectionClass", value: redirectionClass)
                    }
                    if let dataStoreName = dataStoreName {
                        try objectSerializer.serialize(key: "dataStoreName", value: dataStoreName)
                    }
                    if let dataStoreDriver = dataStoreDriver {
                        try objectSerializer.serialize(key: "dataStoreDriver", value: dataStoreDriver)
                    }
                    if let dataStoreURL = dataStoreURL {
                        try objectSerializer.serialize(key: "dataStoreURL", value: dataStoreURL)
                    }
                    if let dataStoreUser = dataStoreUser {
                        try objectSerializer.serialize(key: "dataStoreUser", value: dataStoreUser)
                    }
                    if let dataStorePassword = dataStorePassword {
                        try objectSerializer.serialize(key: "dataStorePassword", value: dataStorePassword)
                    }
                    if let dataStoreTestQuery = dataStoreTestQuery {
                        try objectSerializer.serialize(key: "dataStoreTestQuery", value: dataStoreTestQuery)
                    }
                    if let dataStoreLogFile = dataStoreLogFile {
                        try objectSerializer.serialize(key: "dataStoreLogFile", value: dataStoreLogFile)
                    }
                    if let dataStoreInitConns = dataStoreInitConns {
                        try objectSerializer.serialize(key: "dataStoreInitConns", value: dataStoreInitConns)
                    }
                    if let dataStoreMaxConns = dataStoreMaxConns {
                        try objectSerializer.serialize(key: "dataStoreMaxConns", value: dataStoreMaxConns)
                    }
                    if let dataStoreConnUsageLimit = dataStoreConnUsageLimit {
                        try objectSerializer.serialize(key: "dataStoreConnUsageLimit", value: dataStoreConnUsageLimit)
                    }
                    if let dataStoreLogLevel = dataStoreLogLevel {
                        try objectSerializer.serialize(key: "dataStoreLogLevel", value: dataStoreLogLevel)
                    }
                    if let maxURLLength = maxURLLength {
                        try objectSerializer.serialize(key: "maxURLLength", value: maxURLLength)
                    }
                    if let mailHost = mailHost {
                        try objectSerializer.serialize(key: "mailHost", value: mailHost)
                    }
                    if let mailHostOverride = mailHostOverride {
                        try objectSerializer.serialize(key: "mailHostOverride", value: mailHostOverride)
                    }
                    if let log = log {
                        try objectSerializer.serialize(key: "log", value: log)
                    }
                    if let logLocation = logLocation {
                        try objectSerializer.serialize(key: "logLocation", value: logLocation)
                    }
                    if let logMaxSize = logMaxSize {
                        try objectSerializer.serialize(key: "logMaxSize", value: logMaxSize)
                    }
                    if let dataLog = dataLog {
                        try objectSerializer.serialize(key: "dataLog", value: dataLog)
                    }
                    if let dataLogLocation = dataLogLocation {
                        try objectSerializer.serialize(key: "dataLogLocation", value: dataLogLocation)
                    }
                    if let dataLogMaxSize = dataLogMaxSize {
                        try objectSerializer.serialize(key: "dataLogMaxSize", value: dataLogMaxSize)
                    }
                    if let removePageCache = removePageCache {
                        try objectSerializer.serialize(key: "removePageCache", value: removePageCache)
                    }
                    if let removeTemplateCache = removeTemplateCache {
                        try objectSerializer.serialize(key: "removeTemplateCache", value: removeTemplateCache)
                    }
                    if let fileTransferFolder = fileTransferFolder {
                        try objectSerializer.serialize(key: "fileTransferFolder", value: fileTransferFolder)
                    }
                    if let lookInContext = lookInContext {
                        try objectSerializer.serialize(key: "lookInContext", value: lookInContext)
                    }
                    if let adminGroupID = adminGroupID {
                        try objectSerializer.serialize(key: "adminGroupID", value: adminGroupID)
                    }
                    if let betaServer = betaServer {
                        try objectSerializer.serialize(key: "betaServer", value: betaServer)
                    }
                }
            }
        }

        struct ServletMapping: Codable, JSONSerializable, JSONDeserializable, Equatable {
            let cofaxCDS, cofaxEmail, cofaxAdmin, fileServlet: String
            let cofaxTools: String

            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
                return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var cofaxCDS: String?
                    var cofaxEmail: String?
                    var cofaxAdmin: String?
                    var fileServlet: String?
                    var cofaxTools: String?

                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "cofaxCDS":
                            cofaxCDS = try valueDeserializer.deserialize(String.self)
                        case "cofaxEmail":
                            cofaxEmail = try valueDeserializer.deserialize(String.self)
                        case "cofaxAdmin":
                            cofaxAdmin = try valueDeserializer.deserialize(String.self)
                        case "fileServlet":
                            fileServlet = try valueDeserializer.deserialize(String.self)
                        case "cofaxTools":
                            cofaxTools = try valueDeserializer.deserialize(String.self)
                        default:
                            break // Skip unknown fields
                        }
                        return false
                    }

                    guard let cofaxCDS = cofaxCDS else { throw DeserializationError.keyNotFound("cofaxCDS") }
                    guard let cofaxEmail = cofaxEmail else { throw DeserializationError.keyNotFound("cofaxEmail") }
                    guard let cofaxAdmin = cofaxAdmin else { throw DeserializationError.keyNotFound("cofaxAdmin") }
                    guard let fileServlet = fileServlet else { throw DeserializationError.keyNotFound("fileServlet") }
                    guard let cofaxTools = cofaxTools else { throw DeserializationError.keyNotFound("cofaxTools") }

                    return ServletMapping(cofaxCDS: cofaxCDS, cofaxEmail: cofaxEmail, cofaxAdmin: cofaxAdmin, fileServlet: fileServlet, cofaxTools: cofaxTools)
                }
            }

            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                    try objectSerializer.serialize(key: "cofaxCDS", value: cofaxCDS)
                    try objectSerializer.serialize(key: "cofaxEmail", value: cofaxEmail)
                    try objectSerializer.serialize(key: "cofaxAdmin", value: cofaxAdmin)
                    try objectSerializer.serialize(key: "fileServlet", value: fileServlet)
                    try objectSerializer.serialize(key: "cofaxTools", value: cofaxTools)
                }
            }
        }

        struct Taglib: Codable, JSONSerializable, JSONDeserializable, Equatable {
            let taglibURI, taglibLocation: String

            enum CodingKeys: String, CodingKey {
                case taglibURI = "taglib-uri"
                case taglibLocation = "taglib-location"
            }

            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
                return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var taglibURI: String?
                    var taglibLocation: String?

                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "taglib-uri":
                            taglibURI = try valueDeserializer.deserialize(String.self)
                        case "taglib-location":
                            taglibLocation = try valueDeserializer.deserialize(String.self)
                        default:
                            break // Skip unknown fields
                        }
                        return false
                    }

                    guard let taglibURI = taglibURI else { throw DeserializationError.keyNotFound("taglibURI") }
                    guard let taglibLocation = taglibLocation else { throw DeserializationError.keyNotFound("taglibLocation") }

                    return Taglib(taglibURI: taglibURI, taglibLocation: taglibLocation)
                }
            }

            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                    try objectSerializer.serialize(key: CodingKeys.taglibURI.stringValue, value: taglibURI)
                    try objectSerializer.serialize(key: CodingKeys.taglibLocation.stringValue, value: taglibLocation)
                }
            }
        }
    }
}

extension JSONPass {
    struct Test5: Codable, JSONSerializable, JSONDeserializable, Equatable {
        let image: Image

        enum CodingKeys: String, CodingKey {
            case image = "Image"
        }

        static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
            return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                var image: Image?

                try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                    switch key {
                    case "Image":
                        image = try valueDeserializer.deserialize(Image.self)
                    default:
                        break // Skip unknown fields
                    }
                    return false
                }

                guard let image = image else {
                    throw DeserializationError.keyNotFound("image")
                }

                return Test5(image: image)
            }
        }

        func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
            try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                try objectSerializer.serialize(key: CodingKeys.image.stringValue, value: image)
            }
        }

        struct Image: Codable, JSONSerializable, JSONDeserializable, Equatable {
            let width, height: Int
            let title: String
            let thumbnail: Thumbnail
            let ids: [Int]

            enum CodingKeys: String,  CodingKey {
                case width = "Width"
                case height = "Height"
                case title = "Title"
                case thumbnail = "Thumbnail"
                case ids = "IDs"
            }

            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
                return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var width: Int?
                    var height: Int?
                    var title: String?
                    var thumbnail: Thumbnail?
                    var ids: [Int]?

                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "Width":
                            width = try valueDeserializer.deserialize(Int.self)
                        case "Height":
                            height = try valueDeserializer.deserialize(Int.self)
                        case "Title":
                            title = try valueDeserializer.deserialize(String.self)
                        case "Thumbnail":
                            thumbnail = try valueDeserializer.deserialize(Thumbnail.self)
                        case "IDs":
                            ids = try valueDeserializer.deserialize([Int].self)
                        default:
                            break // Skip unknown fields
                        }
                        return false
                    }

                    guard let width = width else { throw DeserializationError.keyNotFound("width") }
                    guard let height = height else { throw DeserializationError.keyNotFound("height") }
                    guard let title = title else { throw DeserializationError.keyNotFound("title") }
                    guard let thumbnail = thumbnail else { throw DeserializationError.keyNotFound("thumbnail") }
                    guard let ids = ids else { throw DeserializationError.keyNotFound("ids") }

                    return Image(width: width, height: height, title: title, thumbnail: thumbnail, ids: ids)
                }
            }

            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                    try objectSerializer.serialize(key: CodingKeys.width.stringValue, value: width)
                    try objectSerializer.serialize(key: CodingKeys.height.stringValue, value: height)
                    try objectSerializer.serialize(key: CodingKeys.title.stringValue, value: title)
                    try objectSerializer.serialize(key: CodingKeys.thumbnail.stringValue, value: thumbnail)
                    try objectSerializer.serialize(key: CodingKeys.ids.stringValue, value: ids)
                }
            }
        }

        struct Thumbnail: Codable, JSONSerializable, JSONDeserializable, Equatable {
            let url: String
            let height: Int
            let width: String

            enum CodingKeys: String, CodingKey {
                case url = "Url"
                case height = "Height"
                case width = "Width"
            }

            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
                return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var url: String?
                    var height: Int?
                    var width: String?

                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "Url":
                            url = try valueDeserializer.deserialize(String.self)
                        case "Height":
                            height = try valueDeserializer.deserialize(Int.self)
                        case "Width":
                            width = try valueDeserializer.deserialize(String.self)
                        default:
                            break // Skip unknown fields
                        }
                        return false
                    }

                    guard let url = url else { throw DeserializationError.keyNotFound("url") }
                    guard let height = height else { throw DeserializationError.keyNotFound("height") }
                    guard let width = width else { throw DeserializationError.keyNotFound("width") }

                    return Thumbnail(url: url, height: height, width: width)
                }
            }

            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                    try objectSerializer.serialize(key: CodingKeys.url.stringValue, value: url)
                    try objectSerializer.serialize(key: CodingKeys.height.stringValue, value: height)
                    try objectSerializer.serialize(key: CodingKeys.width.stringValue, value: width)
                }
            }
        }
    }
}

extension JSONPass {
    typealias Test6 = [Test6Element]

    struct Test6Element: Codable, JSONSerializable, JSONDeserializable, Equatable {
        let precision: String
        let latitude, longitude: Double
        let address, city, state, zip: String
        let country: String

        enum CodingKeys: String, CodingKey {
            case precision
            case latitude = "Latitude"
            case longitude = "Longitude"
            case address = "Address"
            case city = "City"
            case state = "State"
            case zip = "Zip"
            case country = "Country"
        }

        static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
            return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                var precision: String?
                var latitude: Double?
                var longitude: Double?
                var address: String?
                var city: String?
                var state: String?
                var zip: String?
                var country: String?

                try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                    switch key {
                    case "precision":
                        precision = try valueDeserializer.deserialize(String.self)
                    case "Latitude":
                        latitude = try valueDeserializer.deserialize(Double.self)
                    case "Longitude":
                        longitude = try valueDeserializer.deserialize(Double.self)
                    case "Address":
                        address = try valueDeserializer.deserialize(String.self)
                    case "City":
                        city = try valueDeserializer.deserialize(String.self)
                    case "State":
                        state = try valueDeserializer.deserialize(String.self)
                    case "Zip":
                        zip = try valueDeserializer.deserialize(String.self)
                    case "Country":
                        country = try valueDeserializer.deserialize(String.self)
                    default:
                        break // Skip unknown fields
                    }
                    return false
                }

                guard let precision = precision else { throw DeserializationError.keyNotFound("precision") }
                guard let latitude = latitude else { throw DeserializationError.keyNotFound("latitude") }
                guard let longitude = longitude else { throw DeserializationError.keyNotFound("longitude") }
                guard let address = address else { throw DeserializationError.keyNotFound("address") }
                guard let city = city else { throw DeserializationError.keyNotFound("city") }
                guard let state = state else { throw DeserializationError.keyNotFound("state") }
                guard let zip = zip else { throw DeserializationError.keyNotFound("zip") }
                guard let country = country else { throw DeserializationError.keyNotFound("country") }

                return Test6Element(precision: precision, latitude: latitude, longitude: longitude, address: address, city: city, state: state, zip: zip, country: country)
            }
        }

        func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
            try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                try objectSerializer.serialize(key: CodingKeys.precision.stringValue, value: precision)
                try objectSerializer.serialize(key: CodingKeys.latitude.stringValue, value: latitude)
                try objectSerializer.serialize(key: CodingKeys.longitude.stringValue, value: longitude)
                try objectSerializer.serialize(key: CodingKeys.address.stringValue, value: address)
                try objectSerializer.serialize(key: CodingKeys.city.stringValue, value: city)
                try objectSerializer.serialize(key: CodingKeys.state.stringValue, value: state)
                try objectSerializer.serialize(key: CodingKeys.zip.stringValue, value: zip)
                try objectSerializer.serialize(key: CodingKeys.country.stringValue, value: country)
            }
        }

        static func == (lhs: Self, rhs: Self) -> Bool {
            guard lhs.precision == rhs.precision, lhs.address == rhs.address, lhs.city == rhs.city, lhs.zip == rhs.zip, lhs.country == rhs.country else {
                return false
            }
            guard (lhs.longitude - rhs.longitude).magnitude <= 1e-10 else {
                return false
            }
            guard (lhs.latitude - rhs.latitude).magnitude <= 1e-10 else {
                return false
            }
            return true
        }
    }
}

extension JSONPass {
    struct Test7: Codable, JSONSerializable, JSONDeserializable, Equatable {
        let menu: Menu

        static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
            return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                var menu: Menu?

                try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                    switch key {
                    case "menu":
                        menu = try valueDeserializer.deserialize(Menu.self)
                    default:
                        break // Skip unknown fields
                    }
                    return false
                }

                guard let menu = menu else {
                    throw DeserializationError.keyNotFound("menu")
                }

                return Test7(menu: menu)
            }
        }

        func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
            try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                try objectSerializer.serialize(key: "menu", value: menu)
            }
        }

        struct Menu: Codable, JSONSerializable, JSONDeserializable, Equatable {
            let header: String
            let items: [Item]

            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
                return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var header: String?
                    var items: [Item]?

                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "header":
                            header = try valueDeserializer.deserialize(String.self)
                        case "items":
                            items = try valueDeserializer.deserialize([Item].self)
                        default:
                            break // Skip unknown fields
                        }
                        return false
                    }

                    guard let header = header else { throw DeserializationError.keyNotFound("header") }
                    guard let items = items else { throw DeserializationError.keyNotFound("items") }

                    return Menu(header: header, items: items)
                }
            }

            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                    try objectSerializer.serialize(key: "header", value: header)
                    try objectSerializer.serialize(key: "items", value: items)
                }
            }
        }

        struct Item: Codable, JSONSerializable, JSONDeserializable, Equatable {
            let id: String
            let label: String?

            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
                return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var id: String?
                    var label: String?

                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "id":
                            id = try valueDeserializer.deserialize(String.self)
                        case "label":
                            label = try valueDeserializer.deserialize(String?.self)
                        default:
                            break // Skip unknown fields
                        }
                        return false
                    }

                    guard let id = id else { throw DeserializationError.keyNotFound("id") }

                    return Item(id: id, label: label)
                }
            }

            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                    try objectSerializer.serialize(key: "id", value: id)
                    if let label = label {
                        try objectSerializer.serialize(key: "label", value: label)
                    }
                }
            }
        }
    }
}

extension JSONPass {
    typealias Test8 = [[[[[[[[[[[[[[[[[[[String]]]]]]]]]]]]]]]]]]]
}

extension JSONPass {
    struct Test9: Codable, JSONSerializable, JSONDeserializable, Equatable {
        let objects : [AnyHashable]
        
        init(objects: [AnyHashable]) {
            self.objects = objects
        }

        init(from decoder: Decoder) throws {
            var container = try decoder.unkeyedContainer()
            var decodedObjects = [AnyHashable]()

            decodedObjects.append(try container.decode(String.self))
            decodedObjects.append(try container.decode([String:[String]].self))
            decodedObjects.append(try container.decode([String:String].self))
            decodedObjects.append(try container.decode([String].self))
            decodedObjects.append(try container.decode(Int.self))
            decodedObjects.append(try container.decode(Bool.self))
            decodedObjects.append(try container.decode(Bool.self))
            if try container.decodeNil() {
                decodedObjects.append("<null>")
            }
            decodedObjects.append(try container.decode(SpecialCases.self))
            decodedObjects.append(try container.decode(Float.self))
            decodedObjects.append(try container.decode(Float.self))
            decodedObjects.append(try container.decode(Float.self))
            decodedObjects.append(try container.decode(Int.self))
            decodedObjects.append(try container.decode(Double.self))
            decodedObjects.append(try container.decode(Double.self))
            decodedObjects.append(try container.decode(Double.self))
            decodedObjects.append(try container.decode(Double.self))
            decodedObjects.append(try container.decode(Double.self))
            decodedObjects.append(try container.decode(Double.self))
            decodedObjects.append(try container.decode(String.self))

            self.objects = decodedObjects
        }

        func encode(to encoder: Encoder) throws {
            var container = encoder.unkeyedContainer()

            try container.encode(objects[ 0] as! String)
            try container.encode(objects[ 1] as! [String:[String]])
            try container.encode(objects[ 2] as! [String:String])
            try container.encode(objects[ 3] as! [String])
            try container.encode(objects[ 4] as! Int)
            try container.encode(objects[ 5] as! Bool)
            try container.encode(objects[ 6] as! Bool)
            try container.encodeNil()
            try container.encode(objects[ 8] as! SpecialCases)
            try container.encode(objects[ 9] as! Float)
            try container.encode(objects[10] as! Float)
            try container.encode(objects[11] as! Float)
            try container.encode(objects[12] as! Int)
            try container.encode(objects[13] as! Double)
            try container.encode(objects[14] as! Double)
            try container.encode(objects[15] as! Double)
            try container.encode(objects[16] as! Double)
            try container.encode(objects[17] as! Double)
            try container.encode(objects[18] as! Double)
            try container.encode(objects[19] as! String)
        }

        static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
            return try deserializer.deserializeArray { arrayDeserializer throws(DeserializationError) in
                var deserializedObjects = [AnyHashable]()

                deserializedObjects.append(try arrayDeserializer.deserializeRequiredNext(String.self))
                deserializedObjects.append(try arrayDeserializer.deserializeRequiredNext([String:[String]].self))
                deserializedObjects.append(try arrayDeserializer.deserializeRequiredNext([String:String].self))
                deserializedObjects.append(try arrayDeserializer.deserializeRequiredNext([String].self))
                deserializedObjects.append(try arrayDeserializer.deserializeRequiredNext(Int.self))
                deserializedObjects.append(try arrayDeserializer.deserializeRequiredNext(Bool.self))
                deserializedObjects.append(try arrayDeserializer.deserializeRequiredNext(Bool.self))
                
                try arrayDeserializer.deserializeRequiredNext { (elementDeserializer: consuming _) throws(DeserializationError) in
                    if try elementDeserializer.deserializeNil() {
                        deserializedObjects.append("<null>")
                    }
                    return ()
                }
                
                deserializedObjects.append(try arrayDeserializer.deserializeRequiredNext(SpecialCases.self))
                deserializedObjects.append(try arrayDeserializer.deserializeRequiredNext(Float.self))
                deserializedObjects.append(try arrayDeserializer.deserializeRequiredNext(Float.self))
                deserializedObjects.append(try arrayDeserializer.deserializeRequiredNext(Float.self))
                deserializedObjects.append(try arrayDeserializer.deserializeRequiredNext(Int.self))
                deserializedObjects.append(try arrayDeserializer.deserializeRequiredNext(Double.self))
                deserializedObjects.append(try arrayDeserializer.deserializeRequiredNext(Double.self))
                deserializedObjects.append(try arrayDeserializer.deserializeRequiredNext(Double.self))
                deserializedObjects.append(try arrayDeserializer.deserializeRequiredNext(Double.self))
                deserializedObjects.append(try arrayDeserializer.deserializeRequiredNext(Double.self))
                deserializedObjects.append(try arrayDeserializer.deserializeRequiredNext(Double.self))
                deserializedObjects.append(try arrayDeserializer.deserializeRequiredNext(String.self))

                return Test9(objects: deserializedObjects)
            }
        }

        func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
            try serializer.serializeArray { sequenceSerializer throws(SerializationError) in
                try sequenceSerializer.serialize(objects[ 0] as! String)
                try sequenceSerializer.serialize(objects[ 1] as! [String:[String]])
                try sequenceSerializer.serialize(objects[ 2] as! [String:String])
                try sequenceSerializer.serialize(objects[ 3] as! [String])
                try sequenceSerializer.serialize(objects[ 4] as! Int)
                try sequenceSerializer.serialize(objects[ 5] as! Bool)
                try sequenceSerializer.serialize(objects[ 6] as! Bool)
                try sequenceSerializer.serialize(String?.none)
                try sequenceSerializer.serialize(objects[ 8] as! SpecialCases)
                try sequenceSerializer.serialize(objects[ 9] as! Float)
                try sequenceSerializer.serialize(objects[10] as! Float)
                try sequenceSerializer.serialize(objects[11] as! Float)
                try sequenceSerializer.serialize(objects[12] as! Int)
                try sequenceSerializer.serialize(objects[13] as! Double)
                try sequenceSerializer.serialize(objects[14] as! Double)
                try sequenceSerializer.serialize(objects[15] as! Double)
                try sequenceSerializer.serialize(objects[16] as! Double)
                try sequenceSerializer.serialize(objects[17] as! Double)
                try sequenceSerializer.serialize(objects[18] as! Double)
                try sequenceSerializer.serialize(objects[19] as! String)
            }
        }

        struct SpecialCases : Codable, JSONSerializable, JSONDeserializable, Hashable {
            let integer : UInt64
            let real : Double
            let e : Double
            let E : Double
            let empty_key : Double
            let zero : UInt8
            let one : UInt8
            let space : String
            let quote : String
            let backslash : String
            let controls : String
            let slash : String
            let alpha : String
            let ALPHA : String
            let digit : String
            let _0123456789 : String
            let special : String
            let hex: String
            let `true` : Bool
            let `false` : Bool
            let null : Bool?
            let array : [String]
            let object : [String:String]
            let address : String
            let url : String
            let comment : String
            let special_sequences_key : String
            let spaced : [Int]
            let compact : [Int]
            let jsontext : String
            let quotes : String
            let escapedKey : String

            enum CodingKeys: String, CodingKey {
                case integer
                case real
                case e
                case E
                case empty_key = ""
                case zero
                case one
                case space
                case quote
                case backslash
                case controls
                case slash
                case alpha
                case ALPHA
                case digit
                case _0123456789 = "0123456789"
                case special
                case hex
                case `true`
                case `false`
                case null
                case array
                case object
                case address
                case url
                case comment
                case special_sequences_key = "# -- --> */"
                case spaced = " s p a c e d "
                case compact
                case jsontext
                case quotes
                case escapedKey = "/\\\"\u{CAFE}\u{BABE}\u{AB98}\u{FCDE}\u{bcda}\u{ef4A}\u{08}\u{0C}\n\r\t`1~!@#$%^&*()_+-=[]{}|;:',./<>?"
            }

            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
                return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var integer: UInt64?
                    var real: Double?
                    var e: Double?
                    var E: Double?
                    var empty_key: Double?
                    var zero: UInt8?
                    var one: UInt8?
                    var space: String?
                    var quote: String?
                    var backslash: String?
                    var controls: String?
                    var slash: String?
                    var alpha: String?
                    var ALPHA: String?
                    var digit: String?
                    var _0123456789: String?
                    var special: String?
                    var hex: String?
                    var `true`: Bool?
                    var `false`: Bool?
                    var null: Bool?
                    var array: [String]?
                    var object: [String:String]?
                    var address: String?
                    var url: String?
                    var comment: String?
                    var special_sequences_key: String?
                    var spaced: [Int]?
                    var compact: [Int]?
                    var jsontext: String?
                    var quotes: String?
                    var escapedKey: String?

                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "integer":
                            integer = try valueDeserializer.deserialize(UInt64.self)
                        case "real":
                            real = try valueDeserializer.deserialize(Double.self)
                        case "e":
                            e = try valueDeserializer.deserialize(Double.self)
                        case "E":
                            E = try valueDeserializer.deserialize(Double.self)
                        case "":
                            empty_key = try valueDeserializer.deserialize(Double.self)
                        case "zero":
                            zero = try valueDeserializer.deserialize(UInt8.self)
                        case "one":
                            one = try valueDeserializer.deserialize(UInt8.self)
                        case "space":
                            space = try valueDeserializer.deserialize(String.self)
                        case "quote":
                            quote = try valueDeserializer.deserialize(String.self)
                        case "backslash":
                            backslash = try valueDeserializer.deserialize(String.self)
                        case "controls":
                            controls = try valueDeserializer.deserialize(String.self)
                        case "slash":
                            slash = try valueDeserializer.deserialize(String.self)
                        case "alpha":
                            alpha = try valueDeserializer.deserialize(String.self)
                        case "ALPHA":
                            ALPHA = try valueDeserializer.deserialize(String.self)
                        case "digit":
                            digit = try valueDeserializer.deserialize(String.self)
                        case "0123456789":
                            _0123456789 = try valueDeserializer.deserialize(String.self)
                        case "special":
                            special = try valueDeserializer.deserialize(String.self)
                        case "hex":
                            hex = try valueDeserializer.deserialize(String.self)
                        case "true":
                            `true` = try valueDeserializer.deserialize(Bool.self)
                        case "false":
                            `false` = try valueDeserializer.deserialize(Bool.self)
                        case "null":
                            null = try valueDeserializer.deserialize(Bool?.self)
                        case "array":
                            array = try valueDeserializer.deserialize([String].self)
                        case "object":
                            object = try valueDeserializer.deserialize([String:String].self)
                        case "address":
                            address = try valueDeserializer.deserialize(String.self)
                        case "url":
                            url = try valueDeserializer.deserialize(String.self)
                        case "comment":
                            comment = try valueDeserializer.deserialize(String.self)
                        case "# -- --> */":
                            special_sequences_key = try valueDeserializer.deserialize(String.self)
                        case " s p a c e d ":
                            spaced = try valueDeserializer.deserialize([Int].self)
                        case "compact":
                            compact = try valueDeserializer.deserialize([Int].self)
                        case "jsontext":
                            jsontext = try valueDeserializer.deserialize(String.self)
                        case "quotes":
                            quotes = try valueDeserializer.deserialize(String.self)
                        case "/\\\"\u{CAFE}\u{BABE}\u{AB98}\u{FCDE}\u{bcda}\u{ef4A}\u{08}\u{0C}\n\r\t`1~!@#$%^&*()_+-=[]{}|;:',./<>?":
                            escapedKey = try valueDeserializer.deserialize(String.self)
                        default:
                            break // Skip unknown fields
                        }
                        return false
                    }

                    guard let integer = integer else { throw DeserializationError.keyNotFound("integer") }
                    guard let real = real else { throw DeserializationError.keyNotFound("real") }
                    guard let e = e else { throw DeserializationError.keyNotFound("e") }
                    guard let E = E else { throw DeserializationError.keyNotFound("E") }
                    guard let empty_key = empty_key else { throw DeserializationError.keyNotFound("empty_key") }
                    guard let zero = zero else { throw DeserializationError.keyNotFound("zero") }
                    guard let one = one else { throw DeserializationError.keyNotFound("one") }
                    guard let space = space else { throw DeserializationError.keyNotFound("space") }
                    guard let quote = quote else { throw DeserializationError.keyNotFound("quote") }
                    guard let backslash = backslash else { throw DeserializationError.keyNotFound("backslash") }
                    guard let controls = controls else { throw DeserializationError.keyNotFound("controls") }
                    guard let slash = slash else { throw DeserializationError.keyNotFound("slash") }
                    guard let alpha = alpha else { throw DeserializationError.keyNotFound("alpha") }
                    guard let ALPHA = ALPHA else { throw DeserializationError.keyNotFound("ALPHA") }
                    guard let digit = digit else { throw DeserializationError.keyNotFound("digit") }
                    guard let _0123456789 = _0123456789 else { throw DeserializationError.keyNotFound("_0123456789") }
                    guard let special = special else { throw DeserializationError.keyNotFound("special") }
                    guard let hex = hex else { throw DeserializationError.keyNotFound("hex") }
                    guard let `true` = `true` else { throw DeserializationError.keyNotFound("true") }
                    guard let `false` = `false` else { throw DeserializationError.keyNotFound("false") }
                    guard let array = array else { throw DeserializationError.keyNotFound("array") }
                    guard let object = object else { throw DeserializationError.keyNotFound("object") }
                    guard let address = address else { throw DeserializationError.keyNotFound("address") }
                    guard let url = url else { throw DeserializationError.keyNotFound("url") }
                    guard let comment = comment else { throw DeserializationError.keyNotFound("comment") }
                    guard let special_sequences_key = special_sequences_key else { throw DeserializationError.keyNotFound("special_sequences_key") }
                    guard let spaced = spaced else { throw DeserializationError.keyNotFound("spaced") }
                    guard let compact = compact else { throw DeserializationError.keyNotFound("compact") }
                    guard let jsontext = jsontext else { throw DeserializationError.keyNotFound("jsontext") }
                    guard let quotes = quotes else { throw DeserializationError.keyNotFound("quotes") }
                    guard let escapedKey = escapedKey else { throw DeserializationError.keyNotFound("escapedKey") }

                    return SpecialCases(
                        integer: integer,
                        real: real,
                        e: e,
                        E: E,
                        empty_key: empty_key,
                        zero: zero,
                        one: one,
                        space: space,
                        quote: quote,
                        backslash: backslash,
                        controls: controls,
                        slash: slash,
                        alpha: alpha,
                        ALPHA: ALPHA,
                        digit: digit,
                        _0123456789: _0123456789,
                        special: special,
                        hex: hex,
                        true: `true`,
                        false: `false`,
                        null: null,
                        array: array,
                        object: object,
                        address: address,
                        url: url,
                        comment: comment,
                        special_sequences_key: special_sequences_key,
                        spaced: spaced,
                        compact: compact,
                        jsontext: jsontext,
                        quotes: quotes,
                        escapedKey: escapedKey
                    )
                }
            }

            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                    try objectSerializer.serialize(key: CodingKeys.integer.stringValue, value: integer)
                    try objectSerializer.serialize(key: CodingKeys.real.stringValue, value: real)
                    try objectSerializer.serialize(key: CodingKeys.e.stringValue, value: e)
                    try objectSerializer.serialize(key: CodingKeys.E.stringValue, value: E)
                    try objectSerializer.serialize(key: CodingKeys.empty_key.stringValue, value: empty_key)
                    try objectSerializer.serialize(key: CodingKeys.zero.stringValue, value: zero)
                    try objectSerializer.serialize(key: CodingKeys.one.stringValue, value: one)
                    try objectSerializer.serialize(key: CodingKeys.space.stringValue, value: space)
                    try objectSerializer.serialize(key: CodingKeys.quote.stringValue, value: quote)
                    try objectSerializer.serialize(key: CodingKeys.backslash.stringValue, value: backslash)
                    try objectSerializer.serialize(key: CodingKeys.controls.stringValue, value: controls)
                    try objectSerializer.serialize(key: CodingKeys.slash.stringValue, value: slash)
                    try objectSerializer.serialize(key: CodingKeys.alpha.stringValue, value: alpha)
                    try objectSerializer.serialize(key: CodingKeys.ALPHA.stringValue, value: ALPHA)
                    try objectSerializer.serialize(key: CodingKeys.digit.stringValue, value: digit)
                    try objectSerializer.serialize(key: CodingKeys._0123456789.stringValue, value: _0123456789)
                    try objectSerializer.serialize(key: CodingKeys.special.stringValue, value: special)
                    try objectSerializer.serialize(key: CodingKeys.hex.stringValue, value: hex)
                    try objectSerializer.serialize(key: CodingKeys.true.stringValue, value: `true`)
                    try objectSerializer.serialize(key: CodingKeys.false.stringValue, value: `false`)
                    try objectSerializer.serialize(key: CodingKeys.null.stringValue, value: null)
                    try objectSerializer.serialize(key: CodingKeys.array.stringValue, value: array)
                    try objectSerializer.serialize(key: CodingKeys.object.stringValue, value: object)
                    try objectSerializer.serialize(key: CodingKeys.address.stringValue, value: address)
                    try objectSerializer.serialize(key: CodingKeys.url.stringValue, value: url)
                    try objectSerializer.serialize(key: CodingKeys.comment.stringValue, value: comment)
                    try objectSerializer.serialize(key: CodingKeys.special_sequences_key.stringValue, value: special_sequences_key)
                    try objectSerializer.serialize(key: CodingKeys.spaced.stringValue, value: spaced)
                    try objectSerializer.serialize(key: CodingKeys.compact.stringValue, value: compact)
                    try objectSerializer.serialize(key: CodingKeys.jsontext.stringValue, value: jsontext)
                    try objectSerializer.serialize(key: CodingKeys.quotes.stringValue, value: quotes)
                    try objectSerializer.serialize(key: CodingKeys.escapedKey.stringValue, value: escapedKey)
                }
            }
        }
    }
}

extension JSONPass {
    typealias Test10 = [String:[String:String]]
    typealias Test11 = [String:String]
}

extension JSONPass {
    struct Test12: Codable, JSONSerializable, JSONDeserializable, Equatable {
        let query: Query

        static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
            return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                var query: Query?

                try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                    switch key {
                    case "query":
                        query = try valueDeserializer.deserialize(Query.self)
                    default:
                        break // Skip unknown fields
                    }
                    return false
                }

                guard let query = query else {
                    throw DeserializationError.keyNotFound("query")
                }

                return Test12(query: query)
            }
        }

        func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
            try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                try objectSerializer.serialize(key: "query", value: query)
            }
        }

        struct Query: Codable, JSONSerializable, JSONDeserializable, Equatable {
            let pages: Pages

            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
                return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var pages: Pages?

                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "pages":
                            pages = try valueDeserializer.deserialize(Pages.self)
                        default:
                            break // Skip unknown fields
                        }
                        return false
                    }

                    guard let pages = pages else {
                        throw DeserializationError.keyNotFound("pages")
                    }

                    return Query(pages: pages)
                }
            }

            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                    try objectSerializer.serialize(key: "pages", value: pages)
                }
            }
        }

        struct Pages: Codable, JSONSerializable, JSONDeserializable, Equatable {
            let the80348: The80348

            enum CodingKeys: String, CodingKey {
                case the80348 = "80348"
            }

            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
                return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var the80348: The80348?

                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "80348":
                            the80348 = try valueDeserializer.deserialize(The80348.self)
                        default:
                            break // Skip unknown fields
                        }
                        return false
                    }

                    guard let the80348 = the80348 else {
                        throw DeserializationError.keyNotFound("the80348")
                    }

                    return Pages(the80348: the80348)
                }
            }

            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                    try objectSerializer.serialize(key: CodingKeys.the80348.stringValue, value: the80348)
                }
            }
        }

        struct The80348: Codable, JSONSerializable, JSONDeserializable, Equatable {
            let pageid, ns: Int
            let title: String
            let langlinks: [Langlink]

            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
                return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var pageid: Int?
                    var ns: Int?
                    var title: String?
                    var langlinks: [Langlink]?

                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "pageid":
                            pageid = try valueDeserializer.deserialize(Int.self)
                        case "ns":
                            ns = try valueDeserializer.deserialize(Int.self)
                        case "title":
                            title = try valueDeserializer.deserialize(String.self)
                        case "langlinks":
                            langlinks = try valueDeserializer.deserialize([Langlink].self)
                        default:
                            break // Skip unknown fields
                        }
                        return false
                    }

                    guard let pageid = pageid else { throw DeserializationError.keyNotFound("pageid") }
                    guard let ns = ns else { throw DeserializationError.keyNotFound("ns") }
                    guard let title = title else { throw DeserializationError.keyNotFound("title") }
                    guard let langlinks = langlinks else { throw DeserializationError.keyNotFound("langlinks") }

                    return The80348(pageid: pageid, ns: ns, title: title, langlinks: langlinks)
                }
            }

            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                    try objectSerializer.serialize(key: "pageid", value: pageid)
                    try objectSerializer.serialize(key: "ns", value: ns)
                    try objectSerializer.serialize(key: "title", value: title)
                    try objectSerializer.serialize(key: "langlinks", value: langlinks)
                }
            }
        }

        struct Langlink: Codable, JSONSerializable, JSONDeserializable, Equatable {
            let lang, asterisk: String

            enum CodingKeys: String, CodingKey {
                case lang
                case asterisk = "*"
            }

            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
                return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var lang: String?
                    var asterisk: String?

                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "lang":
                            lang = try valueDeserializer.deserialize(String.self)
                        case "*":
                            asterisk = try valueDeserializer.deserialize(String.self)
                        default:
                            break // Skip unknown fields
                        }
                        return false
                    }

                    guard let lang = lang else { throw DeserializationError.keyNotFound("lang") }
                    guard let asterisk = asterisk else { throw DeserializationError.keyNotFound("asterisk") }

                    return Langlink(lang: lang, asterisk: asterisk)
                }
            }

            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                    try objectSerializer.serialize(key: CodingKeys.lang.stringValue, value: lang)
                    try objectSerializer.serialize(key: CodingKeys.asterisk.stringValue, value: asterisk)
                }
            }
        }
    }
}

extension JSONPass {
    typealias Test13 = [String:Int]
    typealias Test14 = [String:[String:[String:String]]]
}

extension JSONPass {
    struct Test15: Codable, JSONSerializable, JSONDeserializable, Equatable {
        let attached: Bool
        let klass: String
        let errors: [String:[String]]
        let gid: Int
        let id: ID
        let mpid, name: String
        let properties: Properties
        let state: State
        let type: String
        let version: Int

        enum CodingKeys: String, CodingKey {
            case attached
            case klass = "class"
            case errors, gid, id, mpid, name, properties, state, type, version
        }

        static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
            return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                var attached: Bool?
                var klass: String?
                var errors: [String:[String]]?
                var gid: Int?
                var id: ID?
                var mpid: String?
                var name: String?
                var properties: Properties?
                var state: State?
                var type: String?
                var version: Int?

                try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                    switch key {
                    case "attached":
                        attached = try valueDeserializer.deserialize(Bool.self)
                    case "class":
                        klass = try valueDeserializer.deserialize(String.self)
                    case "errors":
                        errors = try valueDeserializer.deserialize([String:[String]].self)
                    case "gid":
                        gid = try valueDeserializer.deserialize(Int.self)
                    case "id":
                        id = try valueDeserializer.deserialize(ID.self)
                    case "mpid":
                        mpid = try valueDeserializer.deserialize(String.self)
                    case "name":
                        name = try valueDeserializer.deserialize(String.self)
                    case "properties":
                        properties = try valueDeserializer.deserialize(Properties.self)
                    case "state":
                        state = try valueDeserializer.deserialize(State.self)
                    case "type":
                        type = try valueDeserializer.deserialize(String.self)
                    case "version":
                        version = try valueDeserializer.deserialize(Int.self)
                    default:
                        break // Skip unknown fields
                    }
                    return false
                }

                guard let attached = attached else { throw DeserializationError.keyNotFound("attached") }
                guard let klass = klass else { throw DeserializationError.keyNotFound("klass") }
                guard let errors = errors else { throw DeserializationError.keyNotFound("errors") }
                guard let gid = gid else { throw DeserializationError.keyNotFound("gid") }
                guard let id = id else { throw DeserializationError.keyNotFound("id") }
                guard let mpid = mpid else { throw DeserializationError.keyNotFound("mpid") }
                guard let name = name else { throw DeserializationError.keyNotFound("name") }
                guard let properties = properties else { throw DeserializationError.keyNotFound("properties") }
                guard let state = state else { throw DeserializationError.keyNotFound("state") }
                guard let type = type else { throw DeserializationError.keyNotFound("type") }
                guard let version = version else { throw DeserializationError.keyNotFound("version") }

                return Test15(attached: attached, klass: klass, errors: errors, gid: gid, id: id, mpid: mpid, name: name, properties: properties, state: state, type: type, version: version)
            }
        }

        func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
            try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                try objectSerializer.serialize(key: CodingKeys.attached.stringValue, value: attached)
                try objectSerializer.serialize(key: CodingKeys.klass.stringValue, value: klass)
                try objectSerializer.serialize(key: CodingKeys.errors.stringValue, value: errors)
                try objectSerializer.serialize(key: CodingKeys.gid.stringValue, value: gid)
                try objectSerializer.serialize(key: CodingKeys.id.stringValue, value: id)
                try objectSerializer.serialize(key: CodingKeys.mpid.stringValue, value: mpid)
                try objectSerializer.serialize(key: CodingKeys.name.stringValue, value: name)
                try objectSerializer.serialize(key: CodingKeys.properties.stringValue, value: properties)
                try objectSerializer.serialize(key: CodingKeys.state.stringValue, value: state)
                try objectSerializer.serialize(key: CodingKeys.type.stringValue, value: type)
                try objectSerializer.serialize(key: CodingKeys.version.stringValue, value: version)
            }
        }

        struct ID: Codable, JSONSerializable, JSONDeserializable, Equatable {
            let klass: String
            let inc: Int
            let machine: Int
            let new: Bool
            let time: UInt64
            let timeSecond: UInt64

            enum CodingKeys: String, CodingKey {
                case klass = "class"
                case inc, machine, new, time, timeSecond
            }

            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
                return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var klass: String?
                    var inc: Int?
                    var machine: Int?
                    var new: Bool?
                    var time: UInt64?
                    var timeSecond: UInt64?

                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "class":
                            klass = try valueDeserializer.deserialize(String.self)
                        case "inc":
                            inc = try valueDeserializer.deserialize(Int.self)
                        case "machine":
                            machine = try valueDeserializer.deserialize(Int.self)
                        case "new":
                            new = try valueDeserializer.deserialize(Bool.self)
                        case "time":
                            time = try valueDeserializer.deserialize(UInt64.self)
                        case "timeSecond":
                            timeSecond = try valueDeserializer.deserialize(UInt64.self)
                        default:
                            break // Skip unknown fields
                        }
                        return false
                    }

                    guard let klass = klass else { throw DeserializationError.keyNotFound("klass") }
                    guard let inc = inc else { throw DeserializationError.keyNotFound("inc") }
                    guard let machine = machine else { throw DeserializationError.keyNotFound("machine") }
                    guard let new = new else { throw DeserializationError.keyNotFound("new") }
                    guard let time = time else { throw DeserializationError.keyNotFound("time") }
                    guard let timeSecond = timeSecond else { throw DeserializationError.keyNotFound("timeSecond") }

                    return ID(klass: klass, inc: inc, machine: machine, new: new, time: time, timeSecond: timeSecond)
                }
            }

            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                    try objectSerializer.serialize(key: CodingKeys.klass.stringValue, value: klass)
                    try objectSerializer.serialize(key: CodingKeys.inc.stringValue, value: inc)
                    try objectSerializer.serialize(key: CodingKeys.machine.stringValue, value: machine)
                    try objectSerializer.serialize(key: CodingKeys.new.stringValue, value: new)
                    try objectSerializer.serialize(key: CodingKeys.time.stringValue, value: time)
                    try objectSerializer.serialize(key: CodingKeys.timeSecond.stringValue, value: timeSecond)
                }
            }
        }

        final class Properties: Codable, JSONSerializable, JSONDeserializable, Equatable {
            let mpid, type: String
            let dbo: DBO?
            let gid: Int
            let name: String?
            let state: State?
            let apiTimestamp: String?
            let gatewayTimestamp: String?
            let eventData: [String:Float]?

            init(mpid: String, type: String, dbo: DBO?, gid: Int, name: String?, state: State?, apiTimestamp: String?, gatewayTimestamp: String?, eventData: [String:Float]?) {
                self.mpid = mpid
                self.type = type
                self.dbo = dbo
                self.gid = gid
                self.name = name
                self.state = state
                self.apiTimestamp = apiTimestamp
                self.gatewayTimestamp = gatewayTimestamp
                self.eventData = eventData
            }

            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
                return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var mpid: String?
                    var type: String?
                    var dbo: DBO?
                    var gid: Int?
                    var name: String?
                    var state: State?
                    var apiTimestamp: String?
                    var gatewayTimestamp: String?
                    var eventData: [String:Float]?

                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "mpid":
                            mpid = try valueDeserializer.deserialize(String.self)
                        case "type":
                            type = try valueDeserializer.deserialize(String.self)
                        case "dbo":
                            dbo = try valueDeserializer.deserialize(DBO?.self)
                        case "gid":
                            gid = try valueDeserializer.deserialize(Int.self)
                        case "name":
                            name = try valueDeserializer.deserialize(String?.self)
                        case "state":
                            state = try valueDeserializer.deserialize(State?.self)
                        case "apiTimestamp":
                            apiTimestamp = try valueDeserializer.deserialize(String?.self)
                        case "gatewayTimestamp":
                            gatewayTimestamp = try valueDeserializer.deserialize(String?.self)
                        case "eventData":
                            eventData = try valueDeserializer.deserialize([String:Float]?.self)
                        default:
                            break // Skip unknown fields
                        }
                        return false
                    }

                    guard let mpid = mpid else { throw DeserializationError.keyNotFound("mpid") }
                    guard let type = type else { throw DeserializationError.keyNotFound("type") }
                    guard let gid = gid else { throw DeserializationError.keyNotFound("gid") }

                    return Self(mpid: mpid, type: type, dbo: dbo, gid: gid, name: name, state: state, apiTimestamp: apiTimestamp, gatewayTimestamp: gatewayTimestamp, eventData: eventData)
                }
            }

            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                    try objectSerializer.serialize(key: "mpid", value: mpid)
                    try objectSerializer.serialize(key: "type", value: type)
                    if let dbo = dbo {
                        try objectSerializer.serialize(key: "dbo", value: dbo)
                    }
                    try objectSerializer.serialize(key: "gid", value: gid)
                    if let name = name {
                        try objectSerializer.serialize(key: "name", value: name)
                    }
                    if let state = state {
                        try objectSerializer.serialize(key: "state", value: state)
                    }
                    if let apiTimestamp = apiTimestamp {
                        try objectSerializer.serialize(key: "apiTimestamp", value: apiTimestamp)
                    }
                    if let gatewayTimestamp = gatewayTimestamp {
                        try objectSerializer.serialize(key: "gatewayTimestamp", value: gatewayTimestamp)
                    }
                    if let eventData = eventData {
                        try objectSerializer.serialize(key: "eventData", value: eventData)
                    }
                }
            }

            static func == (lhs: Properties, rhs: Properties) -> Bool {
                return lhs.mpid == rhs.mpid && lhs.type == rhs.type && lhs.dbo == rhs.dbo && lhs.gid == rhs.gid && lhs.name == rhs.name && lhs.state == rhs.state && lhs.apiTimestamp == rhs.apiTimestamp && lhs.gatewayTimestamp == rhs.gatewayTimestamp && lhs.eventData == rhs.eventData
            }
        }

        struct DBO: Codable, JSONSerializable, JSONDeserializable, Equatable {
            let id: ID
            let gid: Int
            let mpid: String
            let name: String
            let type: String
            let version: Int

            enum CodingKeys: String, CodingKey {
                case id = "_id"
                case gid, mpid, name, type, version
            }

            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
                return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var id: ID?
                    var gid: Int?
                    var mpid: String?
                    var name: String?
                    var type: String?
                    var version: Int?

                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "_id":
                            id = try valueDeserializer.deserialize(ID.self)
                        case "gid":
                            gid = try valueDeserializer.deserialize(Int.self)
                        case "mpid":
                            mpid = try valueDeserializer.deserialize(String.self)
                        case "name":
                            name = try valueDeserializer.deserialize(String.self)
                        case "type":
                            type = try valueDeserializer.deserialize(String.self)
                        case "version":
                            version = try valueDeserializer.deserialize(Int.self)
                        default:
                            break // Skip unknown fields
                        }
                        return false
                    }

                    guard let id = id else { throw DeserializationError.keyNotFound("id") }
                    guard let gid = gid else { throw DeserializationError.keyNotFound("gid") }
                    guard let mpid = mpid else { throw DeserializationError.keyNotFound("mpid") }
                    guard let name = name else { throw DeserializationError.keyNotFound("name") }
                    guard let type = type else { throw DeserializationError.keyNotFound("type") }
                    guard let version = version else { throw DeserializationError.keyNotFound("version") }

                    return DBO(id: id, gid: gid, mpid: mpid, name: name, type: type, version: version)
                }
            }

            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                    try objectSerializer.serialize(key: CodingKeys.id.stringValue, value: id)
                    try objectSerializer.serialize(key: CodingKeys.gid.stringValue, value: gid)
                    try objectSerializer.serialize(key: CodingKeys.mpid.stringValue, value: mpid)
                    try objectSerializer.serialize(key: CodingKeys.name.stringValue, value: name)
                    try objectSerializer.serialize(key: CodingKeys.type.stringValue, value: type)
                    try objectSerializer.serialize(key: CodingKeys.version.stringValue, value: version)
                }
            }
        }

        struct State: Codable, JSONSerializable, JSONDeserializable, Equatable {
            let apiTimestamp: String
            let attached: Bool
            let klass : String
            let errors: [String:[String]]
            let eventData: [String:Float]
            let gatewayTimestamp: String
            let gid: Int
            let id: ID
            let mpid: String
            let properties: Properties
            let type: String
            let version: Int?

            enum CodingKeys: String, CodingKey {
                case apiTimestamp, attached
                case klass = "class"
                case errors, eventData, gatewayTimestamp, gid, id, mpid, properties, type, version
            }

            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
                return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var apiTimestamp: String?
                    var attached: Bool?
                    var klass: String?
                    var errors: [String:[String]]?
                    var eventData: [String:Float]?
                    var gatewayTimestamp: String?
                    var gid: Int?
                    var id: ID?
                    var mpid: String?
                    var properties: Properties?
                    var type: String?
                    var version: Int?

                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "apiTimestamp":
                            apiTimestamp = try valueDeserializer.deserialize(String.self)
                        case "attached":
                            attached = try valueDeserializer.deserialize(Bool.self)
                        case "class":
                            klass = try valueDeserializer.deserialize(String.self)
                        case "errors":
                            errors = try valueDeserializer.deserialize([String:[String]].self)
                        case "eventData":
                            eventData = try valueDeserializer.deserialize([String:Float].self)
                        case "gatewayTimestamp":
                            gatewayTimestamp = try valueDeserializer.deserialize(String.self)
                        case "gid":
                            gid = try valueDeserializer.deserialize(Int.self)
                        case "id":
                            id = try valueDeserializer.deserialize(ID.self)
                        case "mpid":
                            mpid = try valueDeserializer.deserialize(String.self)
                        case "properties":
                            properties = try valueDeserializer.deserialize(Properties.self)
                        case "type":
                            type = try valueDeserializer.deserialize(String.self)
                        case "version":
                            version = try valueDeserializer.deserialize(Int?.self)
                        default:
                            break // Skip unknown fields
                        }
                        return false
                    }

                    guard let apiTimestamp = apiTimestamp else { throw DeserializationError.keyNotFound("apiTimestamp") }
                    guard let attached = attached else { throw DeserializationError.keyNotFound("attached") }
                    guard let klass = klass else { throw DeserializationError.keyNotFound("klass") }
                    guard let errors = errors else { throw DeserializationError.keyNotFound("errors") }
                    guard let eventData = eventData else { throw DeserializationError.keyNotFound("eventData") }
                    guard let gatewayTimestamp = gatewayTimestamp else { throw DeserializationError.keyNotFound("gatewayTimestamp") }
                    guard let gid = gid else { throw DeserializationError.keyNotFound("gid") }
                    guard let id = id else { throw DeserializationError.keyNotFound("id") }
                    guard let mpid = mpid else { throw DeserializationError.keyNotFound("mpid") }
                    guard let properties = properties else { throw DeserializationError.keyNotFound("properties") }
                    guard let type = type else { throw DeserializationError.keyNotFound("type") }

                    return State(apiTimestamp: apiTimestamp, attached: attached, klass: klass, errors: errors, eventData: eventData, gatewayTimestamp: gatewayTimestamp, gid: gid, id: id, mpid: mpid, properties: properties, type: type, version: version)
                }
            }

            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeDictionary { objectSerializer throws(SerializationError) in
                    try objectSerializer.serialize(key: CodingKeys.apiTimestamp.stringValue, value: apiTimestamp)
                    try objectSerializer.serialize(key: CodingKeys.attached.stringValue, value: attached)
                    try objectSerializer.serialize(key: CodingKeys.klass.stringValue, value: klass)
                    try objectSerializer.serialize(key: CodingKeys.errors.stringValue, value: errors)
                    try objectSerializer.serialize(key: CodingKeys.eventData.stringValue, value: eventData)
                    try objectSerializer.serialize(key: CodingKeys.gatewayTimestamp.stringValue, value: gatewayTimestamp)
                    try objectSerializer.serialize(key: CodingKeys.gid.stringValue, value: gid)
                    try objectSerializer.serialize(key: CodingKeys.id.stringValue, value: id)
                    try objectSerializer.serialize(key: CodingKeys.mpid.stringValue, value: mpid)
                    try objectSerializer.serialize(key: CodingKeys.properties.stringValue, value: properties)
                    try objectSerializer.serialize(key: CodingKeys.type.stringValue, value: type)
                    if let version = version {
                        try objectSerializer.serialize(key: CodingKeys.version.stringValue, value: version)
                    }
                }
            }
        }
    }
}
