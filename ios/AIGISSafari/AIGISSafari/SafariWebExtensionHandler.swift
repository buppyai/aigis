//
//  SafariWebExtensionHandler.swift
//  AIGISSafari
//

import SafariServices
import os.log

class SafariWebExtensionHandler: NSObject, NSExtensionRequestHandling {
    
    private let logger = Logger(subsystem: "com.aigis.safariextension", category: "Extension")
    
    func beginRequest(with context: NSExtensionContext) {
        guard let item = context.inputItems.first as? NSExtensionItem,
              let message = item.userInfo?[SFExtensionMessageKey] as? [String: Any] else {
            logger.error("No message received from JavaScript")
            context.completeRequest(returningItems: nil)
            return
        }
        
        logger.info("Received message from extension: \(String(describing: message))")
        
        // Process the message from the content script
        handleMessage(message, context: context)
    }
    
    private func handleMessage(_ message: [String: Any], context: NSExtensionContext) {
        guard let event = message["event"] as? String else {
            logger.warning("Message missing event type")
            completeWithResponse(context: context, response: ["error": "Missing event type"])
            return
        }
        
        // Create AIGIS event
        let aigisEvent = AIGISEvent(
            type: event,
            data: message,
            timestamp: Date()
        )
        
        // Log the event
        AIGISLogger.shared.log(event: aigisEvent)
        
        // Notify the app
        DispatchQueue.main.async {
            NotificationCenter.default.post(
                name: .aigisEventReceived,
                object: aigisEvent
            )
        }
        
        // Handle specific events
        switch event {
        case "PAGE_DETECTED":
            handlePageDetected(message, context: context)
            
        case "CONVERSATION_CONTENT":
            handleConversationContent(message, context: context)
            
        case "API_REQUEST":
            handleAPIRequest(message, context: context)
            
        case "API_RESPONSE":
            handleAPIResponse(message, context: context)
            
        case "REQUEST_BODY":
            handleRequestBody(message, context: context)
            
        case "AI_CHATBOT_DETECTED":
            handleAIChatbotDetected(message, context: context)
            
        default:
            logger.info("Unhandled event type: \(event)")
            completeWithResponse(context: context, response: ["received": true])
        }
    }
    
    private func handlePageDetected(_ message: [String: Any], context: NSExtensionContext) {
        logger.info("AI chatbot page detected: \(message["platform"] ?? "unknown")")
        
        // Check current policy
        let policy = AIGISPolicyManager.shared.currentPolicy
        
        var response: [String: Any] = [
            "received": true,
            "policy": [
                "blockMode": policy.blockMode,
                "monitorMode": policy.monitorMode,
                "apiMode": policy.apiMode
            ]
        ]
        
        // If block mode is enabled, instruct the content script to block
        if policy.blockMode {
            response["action"] = "BLOCK"
            response["reason"] = "Content blocked by AIGIS policy"
        }
        
        completeWithResponse(context: context, response: response)
    }
    
    private func handleConversationContent(_ message: [String: Any], context: NSExtensionContext) {
        // Store or analyze conversation content
        if let content = message["content"] as? String,
           let role = message["role"] as? String {
            logger.info("Conversation content from \(role): \(content.prefix(100))...")
            
            // Analyze content (placeholder for ML/content analysis)
            analyzeContent(content, role: role, platform: message["platform"] as? String)
        }
        
        completeWithResponse(context: context, response: ["received": true])
    }
    
    private func handleAPIRequest(_ message: [String: Any], context: NSExtensionContext) {
        logger.info("API request intercepted: \(message["url"] ?? "unknown")")
        
        // Log API call details
        let policy = AIGISPolicyManager.shared.currentPolicy
        
        var response: [String: Any] = ["received": true]
        
        if !policy.apiMode {
            response["intercept"] = false
        }
        
        completeWithResponse(context: context, response: response)
    }
    
    private func handleAPIResponse(_ message: [String: Any], context: NSExtensionContext) {
        logger.info("API response received")
        
        // Store or process response preview
        if let preview = message["preview"] as? String {
            logger.debug("Response preview: \(preview.prefix(200))...")
        }
        
        completeWithResponse(context: context, response: ["received": true])
    }
    
    private func handleRequestBody(_ message: [String: Any], context: NSExtensionContext) {
        // Process request body (contains user prompts)
        if let body = message["body"] {
            logger.info("Request body captured")
            
            // Could perform analysis on the prompt here
            if let bodyDict = body as? [String: Any],
               let messages = bodyDict["messages"] as? [[String: Any]] {
                for message in messages {
                    if let role = message["role"] as? String,
                       let content = message["content"] as? String {
                        logger.info("\(role): \(content.prefix(100))...")
                    }
                }
            }
        }
        
        completeWithResponse(context: context, response: ["received": true])
    }
    
    private func handleAIChatbotDetected(_ message: [String: Any], context: NSExtensionContext) {
        logger.info("AI chatbot navigation detected")
        
        // Could trigger local notification or alert
        completeWithResponse(context: context, response: [
            "received": true,
            "monitored": true
        ])
    }
    
    private func analyzeContent(_ content: String, role: String, platform: String?) {
        // Placeholder for content analysis
        // This could include:
        // - Sensitive data detection (PII, credentials)
        // - Malicious content detection
        // - Policy violation checks
        // - ML-based content classification
        
        let analysisResult = AIGISContentAnalyzer.shared.analyze(content: content)
        
        if analysisResult.shouldBlock {
            // Trigger block notification
            DispatchQueue.main.async {
                NotificationCenter.default.post(
                    name: .aigisBlockRequested,
                    object: [
                        "reason": analysisResult.reason,
                        "content": content.prefix(100)
                    ]
                )
            }
        }
    }
    
    private func completeWithResponse(context: NSExtensionContext, response: [String: Any]) {
        let responseItem = NSExtensionItem()
        responseItem.userInfo = [SFExtensionMessageKey: response]
        context.completeRequest(returningItems: [responseItem])
    }
}