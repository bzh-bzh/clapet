import Foundation
import OSLog
import AppKit

extension NSNotification.Name {
    
    static let ExternalDisplay = Notification.Name("ExternalDisplay")
    
}

class ExternalDisplayNotifier {
    
    private static let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.clapet", category: "ExternalDisplayNotifier")
    
    static var externalDisplay: Bool = hasExternalDisplay()
    
    static var observer: (() -> Void)? = nil
    
    private static var checkWorkItem: DispatchWorkItem?
    
    private init() {}
    
    static func listen(_ then: @escaping () -> Void) {
        observer = then
        
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleDisplayConnection),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
    }
    
    static func stop() {
        NotificationCenter.default.removeObserver(self)
    }
    
    @objc
    static func handleDisplayConnection(notification: Notification) {
        // Cancel any pending check
        checkWorkItem?.cancel()
        
        // Schedule a new check after 5 seconds
        let workItem = DispatchWorkItem {
            let externalDisplay = hasExternalDisplay()
            
            if externalDisplay != self.externalDisplay {
                self.externalDisplay = externalDisplay
                
                if let observer = observer {
                    observer()
                }
            }
        }
        
        checkWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 5.0, execute: workItem)
    }
    
    private static func hasExternalDisplay() -> Bool {
        logger.info("=== Display Detection Debug ===")
        
        var displayCount: UInt32 = 0
        let maxDisplays: UInt32 = 16
        var onlineDisplays = [CGDirectDisplayID](repeating: 0, count: Int(maxDisplays))
        
        guard CGGetOnlineDisplayList(maxDisplays, &onlineDisplays, &displayCount) == .success else {
            logger.error("Failed to get online display list")
            return false
        }
        
        logger.info("Total online displays: \(displayCount)")
        
        var externalCount = 0
        
        for i in 0..<Int(displayCount) {
            let displayID = onlineDisplays[i]
            let displayName = getDisplayName(for: displayID)
            let isBuiltin = CGDisplayIsBuiltin(displayID)
            let isActive = CGDisplayIsActive(displayID)
            let isAsleep = CGDisplayIsAsleep(displayID)
            
            logger.info("Display \(i): '\(displayName)' ID=\(displayID), isBuiltin=\(isBuiltin), isActive=\(isActive), isAsleep=\(isAsleep)")
            
            // Only count external displays that are active and have a valid name
            if isBuiltin == 0 && isActive != 0 && !displayName.isEmpty {
                externalCount += 1
            }
        }
        
        logger.info("External displays found: \(externalCount)")
        logger.info("=== End Display Detection Debug ===")
        
        return externalCount > 0
    }
    
    private static func getDisplayName(for displayID: CGDirectDisplayID) -> String {
        // Try to find the corresponding NSScreen to get the localized name
        let description: NSDeviceDescriptionKey = NSDeviceDescriptionKey(rawValue: "NSScreenNumber")
        
        if let screen = NSScreen.screens.first(where: { screen in
            guard let screenID = screen.deviceDescription[description] as? NSNumber else {
                return false
            }
            return screenID.uint32Value == displayID
        }) {
            return screen.localizedName
        }
        
        return "Unknown Display"
    }
    
}
