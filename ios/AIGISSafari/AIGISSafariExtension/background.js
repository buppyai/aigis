// AIGIS Safari Extension - Background Script
// Handles native messaging with the iOS app

// State management
const state = {
    connected: false,
    port: null,
    currentTab: null,
    policy: {
        blockMode: false,
        reason: null
    }
};

// Native app communication
const NATIVE_APP_ID = 'com.aigis.safariextension';

// Initialize
function initialize() {
    console.log('[AIGIS Background] Initializing...');
    
    setupNativeMessaging();
    setupTabListeners();
    setupMessageRouting();
}

// Set up native messaging port
function setupNativeMessaging() {
    try {
        // Try to connect to native app
        if (typeof browser !== 'undefined' && browser.runtime) {
            connectToNativeApp();
        }
    } catch (e) {
        console.error('[AIGIS] Failed to setup native messaging:', e);
    }
}

function connectToNativeApp() {
    try {
        state.port = browser.runtime.connectNative(NATIVE_APP_ID);
        
        state.port.onMessage.addListener((message) => {
            handleNativeMessage(message);
        });
        
        state.port.onDisconnect.addListener(() => {
            console.log('[AIGIS] Native app disconnected');
            state.connected = false;
            state.port = null;
            
            // Attempt to reconnect after delay
            setTimeout(connectToNativeApp, 5000);
        });
        
        state.connected = true;
        console.log('[AIGIS] Connected to native app');
        
        // Send initial handshake
        sendToNativeApp({
            event: 'EXTENSION_READY',
            version: browser.runtime.getManifest().version
        });
        
    } catch (e) {
        console.error('[AIGIS] Could not connect to native app:', e);
    }
}

// Handle messages from native app
function handleNativeMessage(message) {
    console.log('[AIGIS] Received from native app:', message);
    
    switch (message.type) {
        case 'POLICY_UPDATE':
            updatePolicy(message.policy);
            break;
            
        case 'BLOCK_PAGE':
            blockCurrentPage(message.reason);
            break;
            
        case 'UNBLOCK_PAGE':
            unblockCurrentPage();
            break;
            
        case 'GET_STATUS':
            sendStatusToNative();
            break;
            
        case 'PING':
            sendToNativeApp({ type: 'PONG' });
            break;
    }
}

// Send message to native app
function sendToNativeApp(message) {
    if (state.port && state.connected) {
        try {
            state.port.postMessage(message);
        } catch (e) {
            console.error('[AIGIS] Failed to send to native app:', e);
        }
    } else {
        // Queue message for later or log
        console.log('[AIGIS] Not connected to native app, message dropped:', message);
    }
}

// Update policy and notify content script
function updatePolicy(policy) {
    state.policy = { ...state.policy, ...policy };
    
    // Notify content script
    broadcastToContentScripts({
        type: 'APPLY_POLICY',
        policy: state.policy
    });
}

// Block current page
function blockCurrentPage(reason) {
    state.policy.blockMode = true;
    state.policy.reason = reason;
    
    broadcastToContentScripts({
        type: 'APPLY_POLICY',
        policy: state.policy
    });
}

// Unblock current page
function unblockCurrentPage() {
    state.policy.blockMode = false;
    state.policy.reason = null;
    
    broadcastToContentScripts({
        type: 'REMOVE_BLOCK'
    });
}

// Send status to native app
function sendStatusToNative() {
    sendToNativeApp({
        type: 'STATUS',
        connected: state.connected,
        policy: state.policy,
        currentTab: state.currentTab
    });
}

// Set up tab listeners
function setupTabListeners() {
    // Track active tab
    browser.tabs.onActivated.addListener((activeInfo) => {
        state.currentTab = activeInfo.tabId;
        notifyTabChange(activeInfo.tabId);
    });
    
    // Track URL changes
    browser.tabs.onUpdated.addListener((tabId, changeInfo, tab) => {
        if (changeInfo.url) {
            checkForAIChatbot(tabId, changeInfo.url);
        }
    });
}

// Notify native app of tab change
function notifyTabChange(tabId) {
    browser.tabs.get(tabId).then((tab) => {
        sendToNativeApp({
            event: 'TAB_CHANGED',
            tabId: tabId,
            url: tab.url,
            title: tab.title
        });
        
        checkForAIChatbot(tabId, tab.url);
    });
}

// Check if URL is an AI chatbot
function checkForAIChatbot(tabId, url) {
    const aiHosts = [
        'chatgpt.com',
        'chat.openai.com',
        'claude.ai',
        'gemini.google.com',
        'chat.deepseek.com'
    ];
    
    const isAIChatbot = aiHosts.some(host => url.includes(host));
    
    if (isAIChatbot) {
        sendToNativeApp({
            event: 'AI_CHATBOT_DETECTED',
            url: url,
            tabId: tabId
        });
    }
}

// Set up message routing from content scripts
function setupMessageRouting() {
    browser.runtime.onMessage.addListener((message, sender, sendResponse) => {
        // Handle content script messages
        if (message.type === 'AIGIS_MESSAGE') {
            // Forward to native app
            sendToNativeApp({
                ...message.payload,
                source: 'content_script',
                tabId: sender.tab?.id
            });
            
            sendResponse({ received: true });
            return true;
        }
        
        // Handle popup messages
        if (message.type === 'GET_STATE') {
            sendResponse({
                connected: state.connected,
                policy: state.policy,
                currentTab: state.currentTab
            });
            return true;
        }
        
        if (message.type === 'SET_POLICY') {
            updatePolicy(message.policy);
            sendResponse({ success: true });
            return true;
        }
        
        if (message.type === 'REQUEST_BLOCK') {
            blockCurrentPage(message.reason);
            sendResponse({ success: true });
            return true;
        }
        
        if (message.type === 'REQUEST_UNBLOCK') {
            unblockCurrentPage();
            sendResponse({ success: true });
            return true;
        }
    });
}

// Broadcast to all content scripts
function broadcastToContentScripts(message) {
    browser.tabs.query({}).then((tabs) => {
        tabs.forEach((tab) => {
            browser.tabs.sendMessage(tab.id, message).catch(() => {
                // Tab may not have content script, ignore errors
            });
        });
    });
}

// Start
initialize();