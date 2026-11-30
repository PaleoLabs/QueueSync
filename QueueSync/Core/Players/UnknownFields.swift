//
//  UnknownFields.swift
//  QueueSync › Core › Players
//
//  PURPOSE
//  Lets a saved value keep JSON fields it doesn't know, so a file written
//  by a newer QueueSync isn't stripped when an older one saves it
//  (docs/PLAYERS.md, principle 8: saved files are forward-compatible).
//
//  HOW IT'S USED
//  A type that keeps unknown fields writes its own `init(from:)` and
//  `encode(to:)`, decoding its known keys as usual and then calling
//  `decoder.unknownFields(besides:)` and `encoder.encodeUnknownFields(_:)`.
//  The unknown fields go in a `[String: JSONValue]` property that is never
//  read, only carried along.
//

import Foundation

/// Any JSON value, kept exactly as read.
enum JSONValue: Codable, Hashable, Sendable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case object([String: JSONValue])
    case array([JSONValue])
    case null

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Double.self) {
            self = .number(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([JSONValue].self) {
            self = .array(value)
        } else {
            self = .object(try container.decode([String: JSONValue].self))
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let value): try container.encode(value)
        case .number(let value): try container.encode(value)
        case .bool(let value): try container.encode(value)
        case .object(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .null: try container.encodeNil()
        }
    }
}

/// A coding key made from any string, for reading keys a type doesn't name.
struct AnyCodingKey: CodingKey, Hashable {
    let stringValue: String
    var intValue: Int? { nil }
    init(_ string: String) { stringValue = string }
    init?(stringValue: String) { self.stringValue = stringValue }
    init?(intValue: Int) { return nil }
}

extension Decoder {

    /// The fields of the current JSON object that aren't among `known`.
    ///
    /// - Parameter known: The type's own coding keys.
    /// - Returns: Each unknown key with its value, as read.
    func unknownFields<Key: CodingKey & CaseIterable>(besides known: Key.Type) throws -> [String: JSONValue] {
        let knownNames = Set(Key.allCases.map(\.stringValue))
        let container = try self.container(keyedBy: AnyCodingKey.self)
        var unknown: [String: JSONValue] = [:]
        for key in container.allKeys where !knownNames.contains(key.stringValue) {
            unknown[key.stringValue] = try container.decode(JSONValue.self, forKey: key)
        }
        return unknown
    }
}

extension Encoder {

    /// Writes fields kept by `Decoder.unknownFields(besides:)` back into the
    /// current JSON object, beside the type's own fields.
    func encodeUnknownFields(_ fields: [String: JSONValue]) throws {
        guard !fields.isEmpty else { return }
        var container = self.container(keyedBy: AnyCodingKey.self)
        for (key, value) in fields {
            try container.encode(value, forKey: AnyCodingKey(key))
        }
    }
}
