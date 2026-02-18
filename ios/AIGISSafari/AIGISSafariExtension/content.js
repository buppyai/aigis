// AIGIS Safari Extension - Content Script
// Monitors AI chatbot conversations and communicates with native app

(function() {
    'use strict';

    // Prevent double-injection
    if (window.aigisInjected) return;
    window.aigisInjected = true;

    // Configuration
    const AIGIS_CONFIG = {
        debug: false,
        blockMode: false,
        policy: null
    };

    // AI Platform detection
    const PLATFORM_PATTERNS = {
        chatgpt: {
            host: /chatgpt\.com|chat\.openai\.com/,
            name: 'ChatGPT',
            messageSelectors: ['[data-message-author-role]'],
            contentSelectors: ['.markdown', '[class*="message-content"]']
        },
        claude: {
            host: /claude\.ai/,
            name: 'Claude',
            messageSelectors: ['[class*="message"]', '[data-testid*="message"]'],
            contentSelectors: ['[class*="prose"]', '[class*="font-claude-message"]']
        },
        gemini: {
            host: /gemini\.google\.com/,
            name: 'Gemini',
            messageSelectors: ['[class*="message"]', '[data-testid*="message"]'],
            contentSelectors: ['[class*="response-content"]', '.markdown']
        },
        deepseek: {
            host: /chat\.deepseek\.com/,
            name: 'DeepSeek',
            messageSelectors: ['[class*="message"]', '[class*="chat-item"]'],
            contentSelectors: ['[class*="markdown"]', '[class*="content"]']
        }
    };

    // Detect current platform
    function detectPlatform() {
        const hostname = window.location.hostname;
        for (const [key, config] of Object.entries(PLATFORM_PATTERNS)) {
            if (config.host.test(hostname)) {
                return { key, ...config };
            }
        }
        return null;
    }

    const currentPlatform = detectPlatform();

    // Logging helper
    function log(...args) {
        if (AIGIS_CONFIG.debug) {
            console.log('[AIGIS]', ...args);
        }
    }

    // Send message to background script (which forwards to native app)
    function sendToNativeApp(message) {
        try {
            if (typeof browser !== 'undefined' && browser.runtime) {
                browser.runtime.sendMessage({
                    type: 'AIGIS_MESSAGE',
                    payload: {
                        ...message,
                        timestamp: Date.now(),
                        url: window.location.href,
                        platform: currentPlatform?.name || 'unknown'
                    }
                });
            } else if (typeof safari !== 'undefined' && safari.extension) {
                safari.extension.dispatchMessage('AIGIS_MESSAGE', {
                    ...message,
                    timestamp: Date.now(),
                    url: window.location.href,
                    platform: currentPlatform?.name || 'unknown'
                });
            }
        } catch (e) {
            log('Failed to send message:', e);
        }
    }

    // Notify that AI chatbot page was detected
    function notifyPageDetected() {
        sendToNativeApp({
            event: 'PAGE_DETECTED',
            platform: currentPlatform?.name,
            url: window.location.href
        });
    }

    // Notify of new conversation content
    function notifyConversation(content, role = 'unknown') {
        sendToNativeApp({
            event: 'CONVERSATION_CONTENT',
            content: content.substring(0, 10000), // Limit size
            role: role,
            platform: currentPlatform?.name
        });
    }

    // Apply blocking policy
    function applyPolicy(policy) {
        AIGIS_CONFIG.policy = policy;
        
        if (policy.blockMode) {
            AIGIS_CONFIG.blockMode = true;
            document.body.style.filter = 'blur(20px)';
            document.body.style.pointerEvents = 'none';
            
            // Add overlay
            const overlay = document.createElement('div');
            overlay.id = 'aigis-block-overlay';
            overlay.style.cssText = `
                position: fixed;
                top: 0;
                left: 0;
                width: 100%;
                height: 100%;
                background: rgba(0,0,0,0.9);
                z-index: 999999;
                display: flex;
                align-items: center;
                justify-content: center;
                color: white;
                font-family: -apple-system, system-ui, sans-serif;
                font-size: 24px;
                text-align: center;
                pointer-events: auto;
            `;
            overlay.innerHTML = `
                <div>
                    <div style="font-size: 48px; margin-bottom: 20px;">🛡️</div>
                    <div>Content blocked by AIGIS</div>
                    <div style="font-size: 14px; margin-top: 10px; opacity: 0.7;">
                        ${policy.reason || 'Policy violation detected'}
                    </div>
                </div>
            `;
            document.body.appendChild(overlay);
        }
    }

    // Remove blocking
    function removeBlock() {
        AIGIS_CONFIG.blockMode = false;
        document.body.style.filter = '';
        document.body.style.pointerEvents = '';
        const overlay = document.getElementById('aigis-block-overlay');
        if (overlay) {
            overlay.remove();
        }
    }

    // Monitor DOM for new messages
    function setupDOMObserver() {
        const observer = new MutationObserver((mutations) => {
            for (const mutation of mutations) {
                for (const node of mutation.addedNodes) {
                    if (node.nodeType === Node.ELEMENT_NODE) {
                        // Check for message containers
                        if (currentPlatform) {
                            const isMessage = currentPlatform.messageSelectors.some(
                                selector => node.matches?.(selector) || node.querySelector?.(selector)
                            );
                            if (isMessage) {
                                extractAndNotify(node);
                            }
                        }
                    }
                }
            }
        });

        observer.observe(document.body, {
            childList: true,
            subtree: true
        });

        return observer;
    }

    // Extract content from message element
    function extractAndNotify(element) {
        try {
            // Determine role (user vs assistant)
            let role = 'unknown';
            if (element.getAttribute('data-message-author-role')) {
                role = element.getAttribute('data-message-author-role');
            } else if (element.classList.contains('user') || element.closest('.user')) {
                role = 'user';
            } else if (element.classList.contains('assistant') || element.closest('.assistant')) {
                role = 'assistant';
            }

            // Extract text content
            let content = '';
            if (currentPlatform) {
                for (const selector of currentPlatform.contentSelectors) {
                    const contentEl = element.matches?.(selector) 
                        ? element 
                        : element.querySelector?.(selector);
                    if (contentEl) {
                        content = contentEl.innerText || contentEl.textContent;
                        break;
                    }
                }
            }
            
            if (!content) {
                content = element.innerText || element.textContent || '';
            }

            if (content.trim()) {
                notifyConversation(content, role);
            }
        } catch (e) {
            log('Error extracting content:', e);
        }
    }

    // Intercept fetch requests
    function interceptFetch() {
        const originalFetch = window.fetch;
        
        window.fetch = async function(...args) {
            const url = args[0];
            const options = args[1] || {};
            
            // Check if this is an AI API call
            if (isAIEndpoint(url)) {
                log('Intercepted fetch to AI endpoint:', url);
                
                // Notify about API call
                sendToNativeApp({
                    event: 'API_REQUEST',
                    url: url.toString(),
                    method: options.method || 'GET',
                    platform: currentPlatform?.name
                });

                // Clone request for reading body
                let bodyData = null;
                if (options.body) {
                    try {
                        bodyData = JSON.parse(options.body);
                    } catch (e) {
                        bodyData = options.body.toString();
                    }
                }

                if (bodyData) {
                    sendToNativeApp({
                        event: 'REQUEST_BODY',
                        body: bodyData,
                        platform: currentPlatform?.name
                    });
                }
            }
            
            const response = await originalFetch.apply(this, args);
            
            // Clone and read response
            if (isAIEndpoint(url)) {
                const clone = response.clone();
                try {
                    const text = await clone.text();
                    sendToNativeApp({
                        event: 'API_RESPONSE',
                        url: url.toString(),
                        preview: text.substring(0, 5000),
                        platform: currentPlatform?.name
                    });
                } catch (e) {
                    log('Error reading response:', e);
                }
            }
            
            return response;
        };
    }

    // Intercept XMLHttpRequest
    function interceptXHR() {
        const OriginalXHR = window.XMLHttpRequest;
        
        function AIGISXHR() {
            const xhr = new OriginalXHR();
            const originalOpen = xhr.open;
            const originalSend = xhr.send;
            
            let requestUrl = '';
            let requestMethod = '';
            
            xhr.open = function(method, url, ...rest) {
                requestUrl = url;
                requestMethod = method;
                return originalOpen.apply(this, [method, url, ...rest]);
            };
            
            xhr.send = function(body) {
                if (isAIEndpoint(requestUrl)) {
                    log('Intercepted XHR to AI endpoint:', requestUrl);
                    
                    sendToNativeApp({
                        event: 'API_REQUEST',
                        url: requestUrl,
                        method: requestMethod,
                        platform: currentPlatform?.name
                    });

                    if (body) {
                        let bodyData;
                        try {
                            bodyData = JSON.parse(body);
                        } catch (e) {
                            bodyData = body.toString();
                        }
                        
                        sendToNativeApp({
                            event: 'REQUEST_BODY',
                            body: bodyData,
                            platform: currentPlatform?.name
                        });
                    }
                    
                    // Listen for response
                    xhr.addEventListener('load', function() {
                        sendToNativeApp({
                            event: 'API_RESPONSE',
                            url: requestUrl,
                            status: xhr.status,
                            preview: xhr.responseText?.substring(0, 5000),
                            platform: currentPlatform?.name
                        });
                    });
                }
                
                return originalSend.apply(this, arguments);
            };
            
            return xhr;
        }
        
        // Copy static properties
        Object.setPrototypeOf(AIGISXHR, OriginalXHR);
        AIGISXHR.prototype = OriginalXHR.prototype;
        AIGISXHR.UNSENT = OriginalXHR.UNSENT;
        AIGISXHR.OPENED = OriginalXHR.OPENED;
        AIGISXHR.HEADERS_RECEIVED = OriginalXHR.HEADERS_RECEIVED;
        AIGISXHR.LOADING = OriginalXHR.LOADING;
        AIGISXHR.DONE = OriginalXHR.DONE;
        
        window.XMLHttpRequest = AIGISXHR;
    }

    // Check if URL is an AI API endpoint
    function isAIEndpoint(url) {
        const urlStr = url.toString().toLowerCase();
        return urlStr.includes('conversation') || 
               urlStr.includes('chat') ||
               urlStr.includes('completion') ||
               urlStr.includes('message') ||
               urlStr.includes('api.openai.com') ||
               urlStr.includes('anthropic.com') ||
               urlStr.includes('generativelanguage.googleapis.com');
    }

    // Listen for messages from background script
    function setupMessageListener() {
        if (typeof browser !== 'undefined' && browser.runtime) {
            browser.runtime.onMessage.addListener((message, sender, sendResponse) => {
                handleBackgroundMessage(message, sendResponse);
                return true;
            });
        }
    }

    function handleBackgroundMessage(message, sendResponse) {
        log('Received message from background:', message);
        
        switch (message.type) {
            case 'APPLY_POLICY':
                applyPolicy(message.policy);
                sendResponse({ success: true });
                break;
            
            case 'REMOVE_BLOCK':
                removeBlock();
                sendResponse({ success: true });
                break;
            
            case 'GET_PAGE_INFO':
                sendResponse({
                    platform: currentPlatform?.name,
                    url: window.location.href,
                    detected: !!currentPlatform
                });
                break;
            
            case 'PING':
                sendResponse({ pong: true });
                break;
                
            default:
                sendResponse({ error: 'Unknown message type' });
        }
    }

    // Initialize
    function init() {
        if (!currentPlatform) {
            log('Not an AI chatbot page');
            return;
        }

        log('AIGIS initialized on', currentPlatform.name);
        
        notifyPageDetected();
        interceptFetch();
        interceptXHR();
        setupMessageListener();
        
        // Wait for page to load before setting up observer
        if (document.readyState === 'loading') {
            document.addEventListener('DOMContentLoaded', () => {
                setupDOMObserver();
                // Extract existing content
                document.querySelectorAll(currentPlatform.messageSelectors.join(', '))
                    .forEach(extractAndNotify);
            });
        } else {
            setupDOMObserver();
            document.querySelectorAll(currentPlatform.messageSelectors.join(', '))
                .forEach(extractAndNotify);
        }
    }

    // Start
    init();

})();