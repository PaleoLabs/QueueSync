//
//  ProductLinks.swift
//  QueueSync › Core › Help
//
//  PURPOSE
//  The one web address the app's links open for now: the About panel,
//  Help › Release Notes, Help › Report a Problem…, the Help window's link
//  when the guide is missing, "How to Get Q2 Pod" (App Store build), and
//  a new version's download page (builds that set UPDATE_CHECK).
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

    /// "How to Get Q2 Pod", shown where a feature needs Q2 Pod in builds
    /// that can't install firmware (the App Store build). A support page,
    /// never the installer or a download. A placeholder for now.
    static let q2PodHelp = placeholder
}
