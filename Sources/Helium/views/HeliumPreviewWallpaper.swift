// SPDX-License-Identifier: GPL-3.0-only
//
//  HeliumPreviewWallpaper.swift
//  Facet · Helium
//
//  Helium previewed widgets on a wallpaper bundled in its own Assets.car.
//  Draw the preview backdrop in code instead so no binary asset or force-unwrap
//  is required and the preview looks consistent on every install.
//

import SwiftUI

struct HeliumPreviewWallpaper: View {
    var body: some View {
        LinearGradient(
            colors: [
                Color(red: 0.10, green: 0.14, blue: 0.28),
                Color(red: 0.22, green: 0.18, blue: 0.40),
                Color(red: 0.38, green: 0.22, blue: 0.44)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}
