//
//  Alert++.swift
//  Cowabunga
//
//  Created by sourcelocation on 30/01/2023.
//

import UIKit

// credit: sourcelocation & TrollTools
var currentUIAlertController: UIAlertController?


fileprivate let errorString = NSLocalizedString("Error", comment: "")
fileprivate let okString = NSLocalizedString("OK", comment: "")
fileprivate let cancelString = NSLocalizedString("Cancel", comment: "")
fileprivate let placeholderString = NSLocalizedString("Text", comment: "")

extension UIApplication {
    
    func dismissAlert(animated: Bool) {
        DispatchQueue.main.async {
            currentUIAlertController?.dismiss(animated: animated)
        }
    }
    func alert(title: String = errorString, body: String, animated: Bool = true, withButton: Bool = true) {
        DispatchQueue.main.async {
            var body = body
            
            if title == errorString {
                // append debug info
                let device = UIDevice.current
                let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
                let appBuild = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? ""
                let systemVersion = device.systemVersion
                body += "\n\(device.systemName) \(systemVersion), version \(appVersion) build \(appBuild) escaped=\(FileManager.default.isReadableFile(atPath: "/var/mobile"))"
            }
            
            currentUIAlertController = UIAlertController(title: title, message: body, preferredStyle: .alert)
            if withButton { currentUIAlertController?.addAction(.init(title: okString, style: .cancel)) }
            self.present(alert: currentUIAlertController!)
        }
    }
    func inputAlert(title: String, body: String, confirmTitle: String = okString, placeholder: String = placeholderString, text: String = "", keyboardType: UIKeyboardType = .default, onOK: @escaping (String) -> (), noCancel: Bool) {
        DispatchQueue.main.async {
            currentUIAlertController = UIAlertController(title: title, message: body, preferredStyle: .alert)
            currentUIAlertController?.addTextField { (textField) in
                textField.placeholder = placeholder
                textField.text = text
                textField.keyboardType = keyboardType
            }
            if !noCancel {
                currentUIAlertController?.addAction(.init(title: cancelString, style: .cancel))
            }
            currentUIAlertController?.addAction(.init(title: confirmTitle, style: noCancel ? .cancel : .default, handler: { _ in
                onOK(currentUIAlertController?.textFields?[0].text ?? "")
            }))
            self.present(alert: currentUIAlertController!)
        }
    }
    func optionsAlert(title: String, body: String, options: [String], preferredStyle: UIAlertController.Style = .actionSheet, onSelection: @escaping (String) -> ()) {
        DispatchQueue.main.async {
            currentUIAlertController = UIAlertController(title: title, message: body, preferredStyle: preferredStyle)
            // add all the options
            for alertOption in options {
                currentUIAlertController?.addAction(.init(title: alertOption, style: .default, handler: { _ in
                    onSelection(alertOption)
                }))
            }
            currentUIAlertController?.addAction(.init(title: cancelString, style: .cancel))
            // present popover for iPads
            let view: UIView? = self.heliumKeyWindow()?.rootViewController?.view
            currentUIAlertController?.popoverPresentationController?.sourceView = view // prevents crashing on iPads
            currentUIAlertController?.popoverPresentationController?.sourceRect = CGRect(x: view?.bounds.midX ?? 0, y: view?.bounds.maxY ?? 0, width: 0, height: 0) // show up at center bottom on iPads
            self.present(alert: currentUIAlertController!)
        }
    }
    func confirmAlert(title: String = errorString, body: String, confirmTitle: String = okString, onOK: @escaping () -> (), noCancel: Bool) {
        DispatchQueue.main.async {
            currentUIAlertController = UIAlertController(title: title, message: body, preferredStyle: .alert)
            if !noCancel {
                currentUIAlertController?.addAction(.init(title: cancelString, style: .cancel))
            }
            currentUIAlertController?.addAction(.init(title: confirmTitle, style: noCancel ? .cancel : .default, handler: { _ in
                onOK()
            }))
            self.present(alert: currentUIAlertController!)
        }
    }
    func change(title: String = errorString, body: String) {
        DispatchQueue.main.async {
            currentUIAlertController?.title = title
            currentUIAlertController?.message = body
        }
    }
    
    private func heliumKeyWindow() -> UIWindow? {
        if #available(iOS 13.0, *) {
            let scenes = connectedScenes.compactMap { $0 as? UIWindowScene }
            let activeScenes = scenes.filter { $0.activationState == .foregroundActive }
            for scene in (activeScenes.isEmpty ? scenes : activeScenes) {
                if let key = scene.windows.first(where: { $0.isKeyWindow }) {
                    return key
                }
            }
        }
        return windows.first(where: { $0.isKeyWindow }) ?? windows.first
    }

    func present(alert: UIAlertController) {
        guard let window = self.heliumKeyWindow(), var topController = window.rootViewController else {
            return
        }
        while let presentedViewController = topController.presentedViewController {
            topController = presentedViewController
        }
        topController.present(alert, animated: true)
    }
}
