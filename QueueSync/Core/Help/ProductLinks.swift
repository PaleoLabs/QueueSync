//
//  ProductLinks.swift
//  QueueSync › Core › Help
//
//  PURPOSE
//  The one web address the app's links open for now: the About panel,
//  Help › Release Notes, Help › Report a Problem…, the Help window's link
//  when the guide is missing, and a new version's download page (builds
//  that set UPDATE_CHECK). A player definition's "how to get" page for a
//  firmware (builds without FIRMWARE_INSTALL) may use it too.
//
//  HOW IT FITS
//  A placeholder until QueueSync's website has its pages; until then they
//  all open this address, so none points at a repository users can't see.
//
//  PRIVACY
//  A fixed address. Nothing about you, your Mac, your library or your
//  player is put in it.
//

import Foundation

/// Web addresses the app opens.
enum ProductLinks {

    /// Where every link goes until the website gives each its own page.
    static let placeholder = URL(string: "https://emediadesigns.com")!
}
