(function(args) {
  'use strict';

  var expose = args.expose;
  var callbacks = {};

  expose.sendMessage = function(name, message) {
    if (typeof chrome !== 'undefined' && chrome.runtime && chrome.runtime.sendMessage) {
      chrome.runtime.sendMessage(
        {
          name: name,
          message: message,
        },
        function(response) {
          if (chrome.runtime.lastError) {
            if (callbacks[name]) {
              throw chrome.runtime.lastError;
            }
            return;
          }
          if (callbacks[name]) {
            callbacks[name](response);
          }
        }
      );
    }
  };

  expose.addMessageListener = function(name, fn) {
    callbacks[name] = fn;
  };

})( (function() {
  if ( typeof exports === "undefined" ) {
    window.md4mefiSendMessage = {};
    return {
      expose: window.md4mefiSendMessage,
    };
  }
  else {
    return {
      expose: exports,
    };
  }
} )() );
