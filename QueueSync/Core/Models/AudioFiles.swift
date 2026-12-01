//
//  AudioFiles.swift
//  QueueSync › Core › Models
//
//  PURPOSE
//  The fixed list of file extensions QueueSync recognises as audio: music
//  it didn't put on the card, audiobook parts, podcast episodes. The same
//  for every player. Whether a player PLAYS a file is a separate question,
//  answered by its audio formats (AudioFormat.swift, AudioOutput.swift).
//

import Foundation

enum AudioFiles {

    /// File extensions treated as audio, lowercased.
    static let recognisedExtensions: Set<String> = [
        "mp3", "m4a", "aac", "flac", "alac", "wav", "aif", "aiff", "ogg", "oga", "opus",
        "wma", "ape", "dsf", "dff", "m4b",
    ]

    /// `true` if `ext` (any case) is a recognised audio extension.
    static func isRecognised(_ ext: String) -> Bool {
        recognisedExtensions.contains(ext.lowercased())
    }
}
