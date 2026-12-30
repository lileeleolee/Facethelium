// SPDX-License-Identifier: GPL-3.0-only
//
//  HeliumTerminusHUD.swift
//  Facet · Helium
//
//  Renders Helium's configured widget sets inside SpringBoard using Terminus's
//  verified RemoteCall session (the same path as Terminus's overlay demo and
//  Facet's RemoteCall actions). The HUD window belongs to SpringBoard, so it
//  needs neither TrollStore entitlements nor a root-persona helper process and
//  never intercepts status bar touches.
//

import Foundation
import UIKit

enum HeliumTerminusHUD {
    private static let queue = DispatchQueue(
        label: "com.huami.facet.helium.terminus-hud",
        qos: .userInitiated
    )
    private static let stateLock = NSLock()
    private static var running = false

    private static let colorPalette: [(CGFloat, CGFloat, CGFloat, String)] = [
        (1.00, 1.00, 1.00, "whiteColor"),
        (0.00, 0.00, 0.00, "blackColor"),
        (1.00, 0.23, 0.19, "redColor"),
        (1.00, 0.58, 0.00, "orangeColor"),
        (1.00, 0.80, 0.00, "yellowColor"),
        (0.20, 0.78, 0.35, "greenColor"),
        (0.35, 0.78, 0.90, "cyanColor"),
        (0.00, 0.48, 1.00, "blueColor"),
        (0.69, 0.32, 0.87, "purpleColor"),
        (0.61, 0.34, 0.71, "magentaColor"),
        (0.56, 0.56, 0.58, "grayColor"),
        (0.67, 0.67, 0.70, "lightGrayColor"),
        (0.33, 0.33, 0.33, "darkGrayColor")
    ]

    static var isAvailable: Bool {
        FacetRemoteCallAvailable()
    }

    private static func colorSelector(for color: UIColor) -> String {
        var r: CGFloat = 1, g: CGFloat = 1, b: CGFloat = 1, a: CGFloat = 1
        guard color.getRed(&r, green: &g, blue: &b, alpha: &a) else {
            return "whiteColor"
        }
        var best = "whiteColor"
        var bestDist = CGFloat.greatestFiniteMagnitude
        for (pr, pg, pb, name) in colorPalette {
            let d = (r - pr) * (r - pr) + (g - pg) * (g - pg) + (b - pb) * (b - pb)
            if d < bestDist {
                bestDist = d
                best = name
            }
        }
        return best
    }

    /// Builds three slots (0 = left, 1 = center, 2 = right) from the saved
    /// Helium preference plist, reusing the HUD's own `formattedAttributedString`
    /// formatter so widget output matches upstream Helium exactly.
    static func makeSlots() -> (slots: [[String: Any]], usedFallback: Bool) {
        let sets = WidgetManager().getWidgetSets()
        let defaults = UserDefaults.standard
        let apiKey = defaults.string(forKey: "apiKey", forPath: USER_DEFAULTS_PATH) ?? ""
        let locale = defaults.string(forKey: "dateLocale", forPath: USER_DEFAULTS_PATH) ?? "en_US"

        var slots: [[String: Any]] = []
        var anyContent = false

        for anchor in 0...2 {
            let candidates = sets.filter {
                $0.isEnabled && $0.anchor == anchor && !$0.widgetIDs.isEmpty
            }
            var parts: [String] = []
            for set in candidates {
                let ids: [[String: Any]] = set.widgetIDs.map { w in
                    var dict = w.config
                    dict["widgetID"] = w.module.rawValue
                    return dict
                }
                let textColor = set.colorDetails.usesCustomColor
                    ? set.colorDetails.color : UIColor.white
                let attr = formattedAttributedString(
                    ids, set.fontSize, textColor, apiKey, locale
                )
                if let value = attr?.string, !value.isEmpty {
                    parts.append(value)
                }
            }
            if !parts.isEmpty { anyContent = true }
            let primary = candidates.first
            let color = primary?.colorDetails.usesCustomColor == true
                ? primary!.colorDetails.color : UIColor.white
            slots.append([
                "text": parts.joined(separator: "  "),
                "fontSize": primary?.fontSize ?? 11.0,
                "color": colorSelector(for: color),
                "bold": primary?.textBold ?? false,
                "visible": !parts.isEmpty
            ])
        }

        if !anyContent {
            // Show a default clock preview immediately so a fresh install can
            // verify the SpringBoard-hosted overlay with one tap.
            let df = DateFormatter()
            df.dateFormat = "HH:mm:ss"
            slots[1] = [
                "text": df.string(from: Date()),
                "fontSize": 12.0,
                "color": "whiteColor",
                "bold": true,
                "visible": true
            ]
        }

        return (slots, !anyContent)
    }

    private static func params(slots: [[String: Any]]) -> [String: Any] {
        return [
            "slots": slots,
            "windowLevel": 1001.0,
            "leftMargin": 10,
            "rightMargin": 10,
            "topOffset": 10,
            "barHeight": 22
        ]
    }

    private static func perform(
        action: String,
        slots: [[String: Any]] = [],
        completion: @escaping (Bool, String) -> Void
    ) {
        stateLock.lock()
        if running {
            stateLock.unlock()
            completion(false, L("A Terminus HUD update is already running."))
            return
        }
        running = true
        stateLock.unlock()

        queue.async {
            var error: NSError?
            let ok = FacetRemoteCallExecute(action, params(slots: slots), nil, &error)
            let message = ok
                ? L("Terminus HUD updated in SpringBoard.")
                : (error?.localizedDescription ?? L("Terminus RemoteCall failed."))
            stateLock.lock()
            running = false
            stateLock.unlock()
            DispatchQueue.main.async {
                completion(ok, message)
            }
        }
    }

    static func install(slots: [[String: Any]], completion: @escaping (Bool, String) -> Void) {
        perform(action: "heliumHUDInstall", slots: slots, completion: completion)
    }

    static func update(slots: [[String: Any]], completion: @escaping (Bool, String) -> Void) {
        perform(action: "heliumHUDUpdate", slots: slots, completion: completion)
    }

    static func dismiss(completion: @escaping (Bool, String) -> Void) {
        perform(action: "heliumHUDDismiss", completion: completion)
    }
}
