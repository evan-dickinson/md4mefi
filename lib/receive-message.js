(function(args) {
  "use strict";
  var md4mefi;

  if (typeof window !== 'undefined' && typeof window.md4mefi !== 'undefined') {
    md4mefi = window.md4mefi;
  }
  else {
    throw "No way to load md4mefi";
  }

  var saveRestore;
  if (typeof window !== 'undefined' && typeof window.md4mefiSaveRestore !== 'undefined') {
    saveRestore = window.md4mefiSaveRestore;
  }

  var persistRecentRecordsAndScheduleAlarm = async function(records, now) {
    if (typeof chrome === 'undefined' || !chrome.storage || !chrome.storage.local || !saveRestore) {
      return;
    }

    var storageKey = saveRestore.getRecentPostsStorageKey();
    if (records.length === 0) {
      await chrome.storage.local.remove(storageKey);
    }
    else {
      var payload = {};
      payload[storageKey] = records;
      await chrome.storage.local.set(payload);
    }

    if (chrome.alarms) {
      var alarmName = saveRestore.getRecentPostsAlarmName();
      var nextExpiry = saveRestore.getNextRecentExpiryTime(records, now);
      if (nextExpiry === null) {
        await chrome.alarms.clear(alarmName);
      }
      else {
        await chrome.alarms.create(alarmName, { when: nextExpiry });
      }
    }
  };

  var pruneStoredRecentMarkdown = async function() {
    if (typeof chrome === 'undefined' || !chrome.storage || !chrome.storage.local || !saveRestore) {
      return [];
    }

    var now = Date.now();
    var storageKey = saveRestore.getRecentPostsStorageKey();
    var data = await chrome.storage.local.get(storageKey);
    var freshRecords = saveRestore.pruneRecentRecords(data[storageKey], now);
    await persistRecentRecordsAndScheduleAlarm(freshRecords, now);
    return freshRecords;
  };

  var messageHandlers = {
    md2html: function(message, callback) {
      var result = md4mefi.md2html(message.markdownTextA, message.markdownTextB);
      callback(result);
    },
    nextLinkNumber: function(message, callback) {
      var markdownTextA = message.markdownTextA;
      var markdownTextB = message.markdownTextB;

      var result = {
        isExtended: message.isExtended,
        nextLinkNumber: md4mefi.nextLinkNumber(markdownTextA, markdownTextB),
        endsInLinkReference: md4mefi.mdEndsInLinkReference(markdownTextA),
      };
      callback(result);
    },
    saveRecentMarkdown: function(message, callback) {
      (async function() {
        try {
          if (typeof chrome === 'undefined' || !chrome.storage || !chrome.storage.local || !saveRestore) {
            callback({ ok: false });
            return;
          }

          var now = Date.now();
          var storageKey = saveRestore.getRecentPostsStorageKey();
          var data = await chrome.storage.local.get(storageKey);
          var records = saveRestore.pruneRecentRecords(data[storageKey], now);
          var entries = Array.isArray(message.entries) ? message.entries : [message];

          for (var i = 0; i < entries.length; i++) {
            var entry = entries[i];
            records = saveRestore.upsertRecentRecord(records, {
              htmlText: entry.htmlText,
              mdText: entry.mdText,
              previousHtmlText: entry.previousHtmlText,
              origin: entry.origin || message.origin || '',
              now: now,
            });
          }

          await persistRecentRecordsAndScheduleAlarm(records, now);
          callback({ ok: true });
        }
        catch (err) {
          console.error('Failed to save recent Markdown:', err);
          callback({ ok: false });
        }
      })();
      return true;
    },
    findRecentMarkdown: function(message, callback) {
      (async function() {
        try {
          if (typeof chrome === 'undefined' || !chrome.storage || !chrome.storage.local || !saveRestore) {
            callback({ markdown: null });
            return;
          }

          var now = Date.now();
          var storageKey = saveRestore.getRecentPostsStorageKey();
          var data = await chrome.storage.local.get(storageKey);
          var result = saveRestore.findMatchingRecentMarkdown(data[storageKey], {
            htmlText: message.htmlText,
            origin: message.origin || '',
            now: now,
          });

          await persistRecentRecordsAndScheduleAlarm(result.records, now);
          callback({ markdown: result.markdown });
        }
        catch (err) {
          console.error('Failed to find recent Markdown:', err);
          callback({ markdown: null });
        }
      })();
      return true;
    },
  };

  if (typeof chrome !== 'undefined' && chrome.runtime) {
    if (chrome.runtime.onMessage) {
      chrome.runtime.onMessage.addListener(function(payload, sender, sendResponse) {
        return messageHandlers[payload.name](payload.message, sendResponse);
      });
    }

    if (chrome.runtime.onStartup) {
      chrome.runtime.onStartup.addListener(function() {
        pruneStoredRecentMarkdown().catch(function(err) {
          console.error('Failed to prune recent Markdown on startup:', err);
        });
      });
    }

    if (chrome.runtime.onInstalled) {
      chrome.runtime.onInstalled.addListener(function() {
        pruneStoredRecentMarkdown().catch(function(err) {
          console.error('Failed to prune recent Markdown on install:', err);
        });
      });
    }

    if (chrome.alarms && chrome.alarms.onAlarm && saveRestore) {
      chrome.alarms.onAlarm.addListener(function(alarm) {
        if (alarm.name === saveRestore.getRecentPostsAlarmName()) {
          pruneStoredRecentMarkdown().catch(function(err) {
            console.error('Failed to prune recent Markdown on alarm:', err);
          });
        }
      });
    }
  }

})( (function() {
  if ( typeof exports === "undefined" ) {
    window.md4mefiReceiveMessage = {};
    return {
      expose: window.md4mefiReceiveMessage,
    };
  }
  else {
    return {
      expose: exports,
    };
  }
} )() );
