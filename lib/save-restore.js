(function(args) {
  'use strict';

  var expose = args.expose;
  var RECENT_POSTS_TTL_MS = 5 * 60 * 1000;
  var RECENT_POSTS_ALARM_NAME = 'md4mefi-prune-recent-posts';

  expose.getStorageKeyPrefix = function() {
    return "md4mefi-";
  };

  expose.getRecentPostsTtlMs = function() {
    return RECENT_POSTS_TTL_MS;
  };

  expose.getRecentPostsStorageKey = function() {
    return expose.getStorageKeyPrefix() + 'recent-posts';
  };

  expose.getRecentPostsAlarmName = function() {
    return RECENT_POSTS_ALARM_NAME;
  };

  expose.isEditPage = function(url) {
    url = url.replace(/#.*$/, '').replace(/\?.*$/, '');
    return /edit-comment\.(mefi|cfm)$/.test(url);
  };

  var normalizeHtml = function(html) {
    if (typeof html !== 'string') {
      return '';
    }
    return html.replace(/\r\n?/g, '\n').trim();
  };

  var readRecentRecords = function(localStorage) {
    if (!localStorage) {
      return [];
    }
    try {
      var raw = localStorage.getItem(expose.getRecentPostsStorageKey());
      if (raw === null) {
        return [];
      }
      var parsed = JSON.parse(raw);
      return Array.isArray(parsed) ? parsed : [];
    }
    catch (e) {
      return [];
    }
  };

  var writeRecentRecords = function(localStorage, records) {
    if (!localStorage) {
      return;
    }
    var storageKey = expose.getRecentPostsStorageKey();
    try {
      if (records.length === 0) {
        localStorage.removeItem(storageKey);
      }
      else {
        localStorage.setItem(storageKey, JSON.stringify(records));
      }
    }
    catch (e) {
      // Ignore storage quota / security errors so posting is never blocked.
    }
  };

  // Return true if this is a page for previewing a new
  // post (e.g., an FPP, a question on Ask)
  expose.isPostPreviewPage = function(url) {
    // Pages for making a new post have forms that
    // lead to one of these pages. Use regex to avoid
    // worrying if the path has a leading slash, or a hostname,
    // or any other weird stuff.

    // Strip the hash off the end
    url = url.replace(/#.*$/, ''); 
    return /post_preview\.(mefi|cfm)$/.test(url) ||
           /post-talk_preview\.(mefi|cfm)$/.test(url);
  };

  expose.isCommentPreviewPage = function(url) {
    // I haven't actually seen the .cfm path in use yet,
    // but include it to be safe.

    url = url.replace(/#.*$/, '');     
    return /post_comment_preview\.mefi$/.test(url) ||
           /post_comment_preview\.cfm$/.test(url);
  };

  // In a server-side preview, the server has populated
  // the comment form(s) with some HTML. See if the
  // markdown we restored is out of date, w/r/t the
  // HTML.
  //
  // Right now, we're just testing for gross failures.
  // Would be nicer to do a more thourough check
  // in the future.

  expose.isRestoredMarkdownStale = function(options) {
    var htmlCommentText = options.htmlCommentText;
    var htmlExtendedText = options.htmlExtendedText;
    var storedJson = options.storedJson;
    var draftId = options.draftId;

    var hasHtmlComment = 
      typeof(htmlCommentText) !== 'undefined' &&
      htmlCommentText !== null &&
      htmlCommentText !== "";
    var hasHtmlExtended = 
      typeof(htmlExtendedText) !== 'undefined' &&
      htmlExtendedText !== null &&
      htmlExtendedText !== "";      
    var hasDraftId =
      typeof(draftId) !== 'undefined' &&
      draftId !== null &&
      draftId !== "";

    if (typeof storedJson === 'undefined' || storedJson === null) {
      // We didn't restore any old JSON data

      if (hasHtmlComment || hasHtmlExtended) {
        // But we *DID* get comments from the server. That's bad. Abort.
        return {
          isStale: true,
          reason: hasDraftId ? 'draft' : 'other',
        };
      }
      else {
        // Nothing saved, nothing from the server. This must be
        // a brand new comment. No need to abort.
        return {
          isStale: false,
          reason: null,
        };
      }
    }

    // We *did* restore saved comments. Compare them to
    // the comments the server provided.
    var hasMdComment = 
      storedJson.hasOwnProperty('comment') &&
      storedJson.comment !== null &&
      storedJson.comment !== "";

    var hasMdExtended = 
      storedJson.hasOwnProperty('extended') &&
      storedJson.extended !== null &&
      storedJson.extended !== "";

    // Abort if we got text in the HTML areas,
    // but the markdown we recovered was just
    // the empty string.
    var isStale =  hasHtmlComment  && !hasMdComment ||
               hasHtmlExtended && !hasMdExtended;
    return {
      isStale: isStale,
      // Don't return 'draft' as a reason here. If we were able to restore
      // saved JSON, then that JSON should match. Any problems we encounter here
      // are *not* simply due to the fact that we're restoring a draft.
      reason: isStale ? 'other' : null,
    };
  };

  //expose.getSessionStorageKey: function(linkId, formSubmitUrl) {
  expose.getSessionStorageKey = function(options) {
    var linkId = options.linkId;
    var formSubmitUrl = options.formSubmitUrl;
    var location = options.location;

    var storageKeyPrefix = expose.getStorageKeyPrefix();

    if (typeof linkId !== 'undefined' && linkId !== null) {
      // This is a comment thread
      return storageKeyPrefix + linkId;
    }
    else if (expose.isPostPreviewPage(formSubmitUrl)) {
      // Store up to one new post for each site.
      return storageKeyPrefix + 'new-post-' + location.hostname;
    }
    else {
      return null;
    }
  };

  expose.saveMarkdownForPreview = function(options) {
    var mdCommentText = options.mdCommentText;  
    var mdExtendedText= options.mdExtendedText;
    var sessionStorage = options.sessionStorage;
    var location = options.location;
    var storageKey = expose.getSessionStorageKey({
      linkId: options.linkId,
      formSubmitUrl: options.formSubmitUrl,
      location: location,
    });

    if (storageKey === null) {
      return;
    }

    var savedDataJson = {
      comment: mdCommentText,
      extended: mdExtendedText,
      url: location.href,
    };
    var savedDataString = JSON.stringify(savedDataJson);

    //console.log("Saving data for preview. Key = " + storageKey + ". Value = " + savedDataString);

    sessionStorage.setItem(storageKey, savedDataString);
  };

  // Get the saved markdown for this session. 
  //restoreMarkdown: function(linkId, formSubmitUrl, location) {
  expose.restoreMarkdown = function(options) {
    var linkId = options.linkId;
    var formSubmitUrl = options.formSubmitUrl;
    var location = options.location;
    var sessionStorage = options.sessionStorage;

    // Only restore markdown if we're doing a preview. If we just, say, opened
    // a second browser tab to the thread's page, then don't restore.
    var isAllowedPath = 
      this.isPostPreviewPage(location.pathname) ||
      this.isCommentPreviewPage(location.pathname);
    if (!isAllowedPath) {
      //console.log("Path disallowed: %j", location);
      return null;
    }

    var storageKey = this.getSessionStorageKey({
      linkId: linkId, 
      formSubmitUrl: formSubmitUrl,
      location: location
    });
    if (storageKey === null) {
      //console.log("No storage key");
      return null;
    }

    var savedDataString = sessionStorage.getItem(storageKey);
    if (savedDataString === null) {
      //console.log("Nothing returned from storage");
      return null;
    }
    sessionStorage.removeItem(storageKey);

    //console.log("Restored data for preview. Key = " + storageKey + ". Value = " + savedDataString);

    var savedDataJson = JSON.parse(savedDataString);
    return savedDataJson;
  };

  expose.deleteMarkdownForPreview = function(options) {
    var sessionStorage = options.sessionStorage;
    var storageKey = expose.getSessionStorageKey({
      linkId: options.linkId,
      formSubmitUrl: options.formSubmitUrl,
      location: options.location,
    });
    if (storageKey === null) {
      return;
    }
    sessionStorage.removeItem(storageKey);
  };

  // Pure helpers for recent-posts Markdown cache (used by both the MV3
  // service worker with chrome.storage.local/chrome.alarms and unit tests).

  expose.pruneRecentRecords = function(records, now) {
    var currentTime = typeof now === 'number' ? now : Date.now();
    if (!Array.isArray(records)) {
      return [];
    }
    return records.filter(function(record) {
      return record &&
        typeof record.timestamp === 'number' &&
        (currentTime - record.timestamp) <= RECENT_POSTS_TTL_MS;
    });
  };

  expose.upsertRecentRecord = function(records, options) {
    var htmlText = options.htmlText;
    var mdText = options.mdText;
    var previousHtmlText = options.previousHtmlText;
    var origin = options.origin || '';
    var now = typeof options.now === 'number' ? options.now : Date.now();

    var freshRecords = expose.pruneRecentRecords(records, now);
    var normalizedHtml = normalizeHtml(htmlText);
    if (normalizedHtml === '' || typeof mdText !== 'string' || mdText.trim() === '') {
      return freshRecords;
    }

    var normalizedPrevHtml = normalizeHtml(previousHtmlText);
    freshRecords = freshRecords.filter(function(record) {
      var sameOrigin = !origin || !record.origin || record.origin === origin;
      if (!sameOrigin) {
        return true;
      }
      var recordHtml = normalizeHtml(record.html);
      if (recordHtml === normalizedHtml) {
        return false;
      }
      if (normalizedPrevHtml !== '' && recordHtml === normalizedPrevHtml) {
        return false;
      }
      return true;
    });

    freshRecords.push({
      html: htmlText,
      markdown: mdText,
      origin: origin,
      timestamp: now,
    });

    return freshRecords;
  };

  expose.findMatchingRecentMarkdown = function(records, options) {
    var htmlText = options.htmlText;
    var origin = options.origin || '';
    var now = typeof options.now === 'number' ? options.now : Date.now();

    var freshRecords = expose.pruneRecentRecords(records, now);
    var targetHtml = normalizeHtml(htmlText);
    if (targetHtml === '') {
      return {
        markdown: null,
        records: freshRecords,
      };
    }

    for (var i = freshRecords.length - 1; i >= 0; i--) {
      var record = freshRecords[i];
      var sameOrigin = !origin || !record.origin || record.origin === origin;
      if (sameOrigin && normalizeHtml(record.html) === targetHtml) {
        return {
          markdown: record.markdown,
          records: freshRecords,
        };
      }
    }

    return {
      markdown: null,
      records: freshRecords,
    };
  };

  // Return the wall-clock timestamp (ms) when the soonest-to-expire cached
  // record should be pruned, or null if no fresh records remain.
  expose.getNextRecentExpiryTime = function(records, now) {
    var freshRecords = expose.pruneRecentRecords(records, now);
    if (freshRecords.length === 0) {
      return null;
    }

    var earliestTimestamp = freshRecords[0].timestamp;
    for (var i = 1; i < freshRecords.length; i++) {
      if (freshRecords[i].timestamp < earliestTimestamp) {
        earliestTimestamp = freshRecords[i].timestamp;
      }
    }

    // Add 1 second past the 5-minute mark so the record is strictly expired
    // when the alarm fires.
    return earliestTimestamp + RECENT_POSTS_TTL_MS + 1000;
  };

  // Delete any cached Markdown records older than 5 minutes.
  expose.pruneRecentMarkdown = function(options) {
    var localStorage = options.localStorage;
    var now = typeof options.now === 'number' ? options.now : Date.now();
    var records = readRecentRecords(localStorage);
    var freshRecords = expose.pruneRecentRecords(records, now);

    writeRecentRecords(localStorage, freshRecords);
    return freshRecords;
  };

  // Prune expired records and store a newly posted or edited message's Markdown & HTML.
  expose.saveRecentMarkdown = function(options) {
    var localStorage = options.localStorage;
    var now = typeof options.now === 'number' ? options.now : Date.now();
    var records = readRecentRecords(localStorage);
    var updatedRecords = expose.upsertRecentRecord(records, {
      htmlText: options.htmlText,
      mdText: options.mdText,
      previousHtmlText: options.previousHtmlText,
      origin: options.origin,
      now: now,
    });

    writeRecentRecords(localStorage, updatedRecords);
    return updatedRecords;
  };

  // Prune expired records and look up cached Markdown matching the given HTML.
  expose.findRecentMarkdown = function(options) {
    var localStorage = options.localStorage;
    var now = typeof options.now === 'number' ? options.now : Date.now();
    var records = readRecentRecords(localStorage);
    var result = expose.findMatchingRecentMarkdown(records, {
      htmlText: options.htmlText,
      origin: options.origin,
      now: now,
    });

    writeRecentRecords(localStorage, result.records);
    return result.markdown;
  };

})( (function() {
  if ( typeof exports === "undefined" ) {
    window.md4mefiSaveRestore = {};
    return {
      expose: window.md4mefiSaveRestore,
    };
  }
  else {
    return {
      expose: exports,
    };
  }
} )() );