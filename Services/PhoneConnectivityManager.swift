//
//  PhoneConnectivityManager.swift
//  For the iPhone companion app
//

import Foundation
import Combine
import WatchConnectivity

class PhoneConnectivityManager: NSObject, ObservableObject {
    static let shared = PhoneConnectivityManager()
    
    @Published var isWatchAppInstalled = false
    @Published var isPaired = false
    @Published var isReachable = false
    
    private override init() {
        super.init()
        
        if WCSession.isSupported() {
            WCSession.default.delegate = self
            WCSession.default.activate()
        }
    }
    
    // MARK: - Send Settings to Watch
    
    func sendSettingsToWatch(bellSchedule: BellScheduleSettings, testing: TestingSettings) {
        guard WCSession.default.activationState == .activated else {
            print("Watch Connectivity not activated")
            return
        }
        
        var context: [String: Any] = [:]
        context["bellSchedule"] = bellSchedule.dictionary
        context["testing"] = testing.dictionary
        context["timestamp"] = Date().timeIntervalSince1970
        
        // Try to send via application context (survives even if watch not reachable)
        do {
            try WCSession.default.updateApplicationContext(context)
            print("Successfully sent settings via application context")
        } catch {
            print("Error updating application context: \(error)")
        }
        
        // If watch is reachable, also send immediately for instant update
        if WCSession.default.isReachable {
            WCSession.default.sendMessage(context, replyHandler: { reply in
                print("Watch acknowledged settings: \(reply)")
            }) { error in
                print("Error sending message to watch: \(error)")
            }
        }
    }
    
    // MARK: - Send Testing Update
    
    func sendTestingUpdate(_ testing: TestingSettings) {
        guard WCSession.default.activationState == .activated else { return }
        
        let message = ["testing": testing.dictionary]
        
        // Send immediate message if reachable
        if WCSession.default.isReachable {
            WCSession.default.sendMessage(message, replyHandler: nil) { error in
                print("Error sending testing update: \(error)")
            }
        }
        
        // Also update application context for persistence
        do {
            var context = WCSession.default.applicationContext
            context["testing"] = testing.dictionary
            context["timestamp"] = Date().timeIntervalSince1970
            try WCSession.default.updateApplicationContext(context)
        } catch {
            print("Error updating testing in context: \(error)")
        }
    }
}

// MARK: - WCSessionDelegate

extension PhoneConnectivityManager: WCSessionDelegate {
    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        if let error = error {
            print("WC Session activation failed: \(error)")
            return
        }
        
        DispatchQueue.main.async {
            self.isPaired = session.isPaired
            self.isWatchAppInstalled = session.isWatchAppInstalled
            self.isReachable = session.isReachable
        }
        
        print("WC Session activated with state: \(activationState.rawValue)")
    }
    
    func sessionDidBecomeInactive(_ session: WCSession) {
        print("WC Session became inactive")
    }
    
    func sessionDidDeactivate(_ session: WCSession) {
        print("WC Session deactivated")
        // Reactivate session
        WCSession.default.activate()
    }
    
    func sessionReachabilityDidChange(_ session: WCSession) {
        DispatchQueue.main.async {
            self.isReachable = session.isReachable
        }
        print("Watch reachability changed: \(session.isReachable)")
    }
    
    func sessionWatchStateDidChange(_ session: WCSession) {
        DispatchQueue.main.async {
            self.isPaired = session.isPaired
            self.isWatchAppInstalled = session.isWatchAppInstalled
        }
    }
    
    // Handle messages from watch (if any)
    func session(_ session: WCSession, didReceiveMessage message: [String : Any]) {
        print("Received message from watch: \(message)")
    }
    
    func session(_ session: WCSession, didReceiveMessage message: [String : Any], replyHandler: @escaping ([String : Any]) -> Void) {
        print("Received message from watch with reply handler: \(message)")
        replyHandler(["status": "received"])
    }
}