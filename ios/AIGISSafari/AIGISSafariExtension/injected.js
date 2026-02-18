// Injected script that runs in the page context
// This allows interception of page-level requests before they happen

(function() {
    'use strict';
    
    // Notify content script that injected script loaded
    window.postMessage({
        type: 'AIGIS_INJECTED_SCRIPT_LOADED',
        timestamp: Date.now()
    }, '*');
    
    // Expose a global handler for direct page communication if needed
    window.aigis = {
        version: '1.0.0',
        notify: function(event, data) {
            window.postMessage({
                type: 'AIGIS_EVENT',
                event: event,
                data: data
            }, '*');
        }
    };
})();