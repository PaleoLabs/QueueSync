//
//  ProductLinks.swift
//  QueueSync › Core › Help
//
//  PURPOSE
//  The one web address the app's links open for now: the About panel,
//  Help › Release Notes, Help › Report a Problem…, the Help window's link
//  when the guide is missing, and a new version's download page.
//
//  HOW IT FITS
//  A placeholder. Where each link really goes (a website, a support page,
//  the App Store) is decided in "Closed source" (#2) and "App Store build"
//  (#3); until then they all open this address, so none points at a
//  repository users can't see.
//
//  PRIVACY
//  A fixed address. Nothing about you, your Mac, your library or your
//  player is put in it.
//

import Foundation

/// Web addresses the app opens.
enum ProductLinks {

    /// Where every link goes until #2 and #3 give each its own address.
    static let placeholder = URL(string: "https://emediadesigns.com")!
}
