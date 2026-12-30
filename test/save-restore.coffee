(() ->
  md4mefi = window.md4mefi
  saveRestore = window.md4mefiSaveRestore

  QUnit.module("Save / Restore")


  # Documentation of the various URLs in use. Partly for documentation completeness,
  # partly for use by simulateSave
  postUrls =
    meFi: # the blue
      hostname: 'www.metafilter.com'
      newPost: 'https://www.metafilter.com/contribute/post_good.mefi?pid=205463'
      postPreviewUrl: '/post_preview.mefi'    
      postPreviewPathname: '/post_preview.mefi'    
      postPreviewHash: ''

      #commentPreview: '/contribute/post_comment_preview.mefi#commentpreview'

      # path + hash
      commentPreviewUrl: '/contribute/post_comment_preview.mefi#commentpreview'

      commentPreviewPathname: '/contribute/post_comment_preview.mefi'
      commentPreviewHash: '#commentPreview'

    askMe: 
      newPost: 'https://ask.metafilter.com/contribute/post.cfm'
      postPreview: 'post_preview.cfm'
      commentPreview: '/contribute/post_comment_preview.mefi#commentpreview'
    fanFare:
      hostname: 'fanfare.metafilter.com'
      newPost: 'https://fanfare.metafilter.com/contribute/post.cfm'
      postPreviewUrl: '/post_preview.cfm'
      postPreviewPathname:'/post_preview.cfm'
      postPreviewhash: ''

      # Path + hash
      commentPreviewUrl: '/contribute/post_comment_preview.mefi#commentpreview'

      commentPreviewPathname: '/contribute/post_comment_preview.mefi'
      commentPreviewHash: '#commentpreview'

      threadPathname: '/2212/Forever-Hitler-on-the-Half-Shell'
      threadLinkId: 2122

  simulateSave = (options) ->
    sessionStorage = options.sessionStorage ? throw new Error
    site           = options.site           ? throw new Error
    type           = options.type           ? throw new Error
    mdCommentText  = options.mdCommentText  ? null
    mdExtendedText = options.mdExtendedText ? null
    if (type != 'comment' && type != 'post') 
      throw new Error("Bad argument 'type': #{type}")

    # Simulate clicking the preview button
    saveRestore.saveMarkdownForPreview
      mdCommentText: mdCommentText
      mdExtendedText: mdExtendedText
      linkId: if (type == 'comment') then postUrls[site].threadLinkId else undefined
      # The URL we're going to, that previews the comment/post
      formSubmitUrl: 
        if (type == 'comment') then postUrls[site].commentPreviewUrl else postUrls[site].postPreviewUrl
      sessionStorage: options.sessionStorage
      location: makeLocation
        # Location of the comment thread
        hostname: postUrls[site].hostname
        pathname: postUrls[site].threadPathname

  simulateLoad = (options) ->
    sessionStorage = options.sessionStorage ? throw new Error
    site           = options.site           ? throw new Error
    type           = options.type           ? throw new Error

    # We have one location object for both this page and the page after submitting
    # the preview form, since we're on a preview page. The preview page leads
    # back to itself.
    #
    # TODO: But that won't be true for all the test cases
    if (type == 'comment')
      location = makeLocation
        hostname: postUrls[site].hostname
        pathname: postUrls[site].commentPreviewPathname 
        hash:     postUrls[site].commentPreviewHash

      linkId = postUrls[site].threadLinkId
    else if (type == 'post')
      location = makeLocation
        hostname: postUrls[site].hostname
        pathname: postUrls[site].postPreviewPathname
        hash:     postUrls[site].postPreviewHash

      linkId = undefined
    else
      throw new Error("Bad argument 'type': #{type}")

    # Load the markdown on the preview page
    formSubmitUrl = location.pathname + location.hash
    savedDataJson = saveRestore.restoreMarkdown 
      linkId: linkId
      formSubmitUrl: formSubmitUrl
      sessionStorage: sessionStorage
      location: location

    return {
      storageKey: saveRestore.getSessionStorageKey 
        linkId: linkId 
        formSubmitUrl: formSubmitUrl
        location: location
      savedDataJson: savedDataJson
    }

  # Mock up a sessionStorage object for testing
  #
  # Adapted from: http://stackoverflow.com/a/11486338/939467
  makeSessionStorage = (initialItems) ->
    items = {}
    sessionStorage = 
      setItem: (key, value) ->
        items[key] = value + ''
      getItem: (key) ->
        if !items.hasOwnProperty(key)
          return null;
        return items[key]
      removeItem: (key) ->
        delete items[key]
      dump: () ->
        for own key, value of items
          console.log("#{key}\t=\t#{value}")

    Object.defineProperty sessionStorage, 'length',
      get: () -> 
        Object.keys(items).length

    # Add the initial items
    initialItems = initialItems || {}
    for own key, value of initialItems
      key = saveRestore.getStorageKeyPrefix() + key
      sessionStorage.setItem(key, value)

    return sessionStorage

  # Create a mock window.location, with sensible MeFi defaults.
  makeLocation = (location) ->
    location ?= {}

    # Abort if we accidentally used a camelcase name.
    ['hostName', 'pathName'].forEach (key) ->
      if location.hasOwnProperty(key) 
        throw new Error("makeLocation: Invalid location key: #{key}")

    location['protocol'] ?= "https:"
    location['hostname'] ?= "www.metafilter.com"
    location['pathname'] ?= "/"
    if !/^\//.test(location['pathname'])
      throw new Error("makeLocation: pathname needs to start with a slash: " +
        location['pathname'])
    if /#/.test(location['pathname'])
      throw new Error("makeLocation: Get that hash out of the pathname")

    location['hash'] ?= ''
    if !/(^$)|^#/.test(location['hash'])
      throw new Error("makeLocation: Hash needs to be empty string or start with #: " +
        location['hash'])

    location['href'] ?= location.protocol + '//' + location.hostname + location.pathname + location.hash
    return location

  QUnit.test 'test sessionStorage mock', (test) ->
    test.expect 8

    sessionStorage = makeSessionStorage()

    test.strictEqual(sessionStorage.length, 0, "session storage starts out empty")

    sessionStorage.setItem('alpha', 'one')
    test.strictEqual(sessionStorage.length, 1, "added one item")
    test.strictEqual(sessionStorage.getItem('alpha'), 'one', "retrieved an item");

    sessionStorage.setItem('beta', 'two')
    test.strictEqual(sessionStorage.length, 2, "added a second item")

    sessionStorage.setItem('beta', 'too')
    test.strictEqual(sessionStorage.length, 2, "replaced an item")
    test.strictEqual(sessionStorage.getItem('beta'), 'too', 'retrieve replaced item');

    sessionStorage.removeItem('beta')
    test.strictEqual(sessionStorage.length, 1, 'deleted an item')
    test.strictEqual(sessionStorage.getItem('beta'), null, "can't retrieve deleted item");



  QUnit.test 'categorize urls', (test) ->
    testCases = [
      # The new post page isn't a preview page (its preview is at a separate URL)
      url: 'https://www.metafilter.com/contribute/post_good.mefi?pid=205463'
      isPostPreview: false
      isCommentPreview: false
    ,
      # form submit URL for the MeFi FPP page
      url: 'post_preview.mefi'
      isPostPreview: true
      isCommentPreview: false
    , 
      # MeFi FPP preview with a hash. I haven't seen one of these
      # in the wild, but we should be prepared for it.
      url: 'post_preview.mefi#foobar'
      isPostPreview: true
      isCommentPreview: false
    ,

      # The FanFare new post page. Not a preview page.
      url: 'https://fanfare.metafilter.com/contribute/post.cfm'
      isPostPreview: false
      isCommentPreview: false
    ,

      # FanFare post preview page. Its URL ends in .cfm,
      # wereas the corresponding page on the blue ends in
      # .mefi
      url: 'post_preview.cfm'    
      isPostPreview: true
      isCommentPreview: false
    ,

      # Again, match up the .cfm URL with a hash.
      # Haven't seen one in the wild, but be prepared
      # for one to exist.
      url: 'post_preview.cfm#foobar'    
      isPostPreview: true
      isCommentPreview: false
    ,

      # MeFi comment preview page
      url: '/contribute/post_comment_preview.mefi#commentpreview'
      isPostPreview: false
      isCommentPreview: true
    ,

      # MeFi comment preview w/o the hash.
      # Haven't seen one in the wild.
      url: '/contribute/post_comment_preview.mefi'
      isPostPreview: false
      isCommentPreview: true
    , 

      # Music: choose what kind of new post you're making.
      url: 'http://music.metafilter.com/contribute/post.cfm'
      isPostPreview: false
      isCommentPreview: false
    ,

      # Music: Post to Music Talk
      url: 'http://music.metafilter.com/contribute/post-talk.cfm'
      isPostPreview: false
      isCommentPreview: false
    ,

      # Music: Preview Music Talk post
      url: 'http://music.metafilter.com/contribute/post-talk_preview.cfm'
      isPostPreview: true
      isCommentPreview: false

    ]

    test.expect 2 * testCases.length

    testCases.forEach (testCase) ->
      test.strictEqual(saveRestore.isPostPreviewPage(testCase.url), 
                      testCase.isPostPreview,  
                      testCase.url)
      test.strictEqual(saveRestore.isCommentPreviewPage(testCase.url), 
                      testCase.isCommentPreview, 
                      testCase.url)


  # Simulate doing one preview of a MeFi FPP
  QUnit.test 'preview mefi fpp', (test) ->
    test.expect 5

    sessionStorage = makeSessionStorage()

    mdCommentText  = "A comment"
    mdExtendedText = "More inside"

    simulateSave
      sessionStorage: sessionStorage
      site: 'meFi'
      type: 'post'
      mdCommentText: mdCommentText
      mdExtendedText: mdExtendedText

    test.strictEqual(sessionStorage.length, 1, "Data saved to session storage")

    loadResults = simulateLoad
      sessionStorage: sessionStorage
      site: 'meFi'
      type: 'post'
    storageKey    = loadResults.storageKey
    savedDataJson = loadResults.savedDataJson

    test.strictEqual(mdCommentText,  savedDataJson.comment,  "comment was restored correctly")
    test.strictEqual(mdExtendedText, savedDataJson.extended, "extended was restored correctly")

    keyValue = sessionStorage.getItem(storageKey)
    test.strictEqual(keyValue, null, "Data was removed from session storage")
    test.strictEqual(sessionStorage.length, 0, "Nothing left in session storage")


  QUnit.test 'submitting an FPP cleans up stray storage for that FPP', (test) ->
    test.expect 3

    sessionStorage = makeSessionStorage()

    test.strictEqual(sessionStorage.length, 0, "session starts out empty")

    mdCommentText = "Blah blah blah, cats, scanners, etc."
    mdExtendedText = "Does anyone read the comments down here?"

    simulateSave
      sessionStorage: sessionStorage
      site: 'meFi'
      type: 'post'
      mdCommentText: mdCommentText
      mdExtendedText: mdExtendedText

    test.strictEqual(sessionStorage.length, 1, "Comment was saved")

    # Simulate a failure to delete when reloading the page, for whatever reason.
    # So don't call getSessionStorageKey.

    # deleteMarkdownForPreview is called when posting the FPP
    saveRestore.deleteMarkdownForPreview
      sessionStorage: sessionStorage
      linkId: null
      formSubmitUrl: "/post_preview.mefi" 
      location:
        makeLocation
          pathname: "/post_preview.mefi"

    test.strictEqual(sessionStorage.length, 0, "Comment was deleted")


  # Simulate previewing a comment on the server side
  QUnit.test 'simulate server-side preview of a comment', (test) ->
    test.expect 5

    sessionStorage = makeSessionStorage()

    mdCommentText = "I really liked this show and/or movie!"
    simulateSave
      sessionStorage: sessionStorage
      site: 'fanFare'
      type: 'comment'
      mdCommentText: mdCommentText

    test.strictEqual(sessionStorage.length, 1, "Comment was saved")

    loadResults = simulateLoad
      sessionStorage: sessionStorage
      site: 'fanFare'
      type: 'comment'
    savedDataJson = loadResults.savedDataJson
    storageKey    = loadResults.storageKey

    test.strictEqual(mdCommentText, savedDataJson.comment, "comment was restored correctly")
    test.strictEqual(null,          savedDataJson.extended, "extended was restored correctly")

    storedItem = sessionStorage.getItem(storageKey)
    test.strictEqual(storedItem, null, "Data was removed from session storage")
    test.strictEqual(sessionStorage.length, 0, "Nothing left in session storage")  

  QUnit.test 'abort on missing markdown', (test) ->
    test.expect 3

    sessionStorage = makeSessionStorage()

    # Don't save any markdown to the session storage.
    # But do try to restore.
    stuff = simulateLoad
      sessionStorage: sessionStorage
      site: 'fanFare'
      type: 'comment'

    savedDataJson = stuff.savedDataJson

    test.strictEqual(null, savedDataJson, "Nothing to restore")

    {isStale, reason} = saveRestore.isRestoredMarkdownStale
      htmlCommentText: "Hello, world"
      htmlExtendedText: null
      storedJson: savedDataJson
    test.strictEqual(isStale, true, "Data is stale")
    test.strictEqual(reason, 'other')


  QUnit.test 'abort on missing extended comment', (test) ->
    test.expect 3
    sessionStorage = makeSessionStorage()

    # Save something with only a comment, nothing in extended
    mdCommentText = "I really liked this show and/or movie!"
    simulateSave
      sessionStorage: sessionStorage
      site: 'fanFare'
      type: 'post'
      mdCommentText: mdCommentText
      mdExtendedText: null

    # Restore the comment
    stuff = simulateLoad
      sessionStorage: sessionStorage
      site: 'fanFare'
      type: 'post'
    savedDataJson = stuff.savedDataJson

    # Ensure that we restored successfully
    test.notStrictEqual null, savedDataJson, "savedDataJson != null"

    # Simulate the server also providing text in the extended comment,
    # that we didn't restore from the preview.
    {isStale, reason} = saveRestore.isRestoredMarkdownStale
      htmlCommentText: mdCommentText
      htmlExtendedText: "the 'more inside' copy"
      storedJson: savedDataJson
    test.strictEqual isStale, true
    test.strictEqual reason, 'other'

  QUnit.test 'null restored data is not stale', (test) ->
    test.expect 4
    # Simulate a new post: Nothing in the HTML comment boxes the server gave us; no restored
    # JSON data.
    {isStale, reason} = saveRestore.isRestoredMarkdownStale('', '', null)
    test.strictEqual(isStale, false, "simulate new post")
    test.strictEqual(reason, null)

    # Comment page: No htmlExtendedText 
    {isStale, reason} = saveRestore.isRestoredMarkdownStale
      htmlCommentText: ''
      htmlExtendedText: undefined
      storedJson: null
    test.strictEqual(isStale, false, "simulate new comment")
    test.strictEqual(reason, null)

  #####################
  #
  # No JSON restored
  #
  QUnit.test 'stored JSON -- no JSON restored', (test) ->
    test.expect 8

    {isStale, reason} = saveRestore.isRestoredMarkdownStale
      htmlCommentText: 'yes'
      htmlExtendedText: null
      storedJson: null
    test.strictEqual(isStale, true, 'server comment = present; stored = null')
    test.strictEqual(reason, 'other')

    {isStale, reason} = saveRestore.isRestoredMarkdownStale
      htmlCommentText: 'yes'
      htmlExtendedText: null
      storedJson: null
      draftId: '42'
    test.strictEqual(isStale, true, 'server comment = present; stored = null; draft = yes')
    test.strictEqual(reason, 'draft')

    {isStale, reason} = saveRestore.isRestoredMarkdownStale
      htmlCommentText: null
      htmlExtendedText: 'yes'
      storedJson: null
    test.strictEqual(isStale, true, 'server extended = present; stored = null')
    test.strictEqual(reason, 'other')

    {isStale, reason} = saveRestore.isRestoredMarkdownStale
      htmlCommentText: null
      htmlExtendedText: 'yes'
      storedJson: null
      draftId: '42'
    test.strictEqual(isStale, true, 'server extended = present; stored = null; draft = yes')
    test.strictEqual(reason, 'draft')    

  #####################
  #
  # Saved JSON is restored; matches what we got from the server
  #
  QUnit.test 'stored JSON -- restored JSON matches server', (test) ->
    test.expect 8

    {isStale, reason} = saveRestore.isRestoredMarkdownStale
      htmlCommentText: 'yes'
      htmlExtendedText: null
      storedJson: 
        comment: 'yes'
        extended: null
    test.strictEqual(isStale, false, 'server comment = present; stored comment = present')
    test.strictEqual(reason, null)

    {isStale, reason} = saveRestore.isRestoredMarkdownStale
      htmlCommentText: 'yes'
      htmlExtendedText: null
      storedJson: 
        comment: 'yes'
        extended: null
      draftId: '42'
    test.strictEqual(isStale, false, 'server comment = present; stored comment = present; draft = yes')
    test.strictEqual(reason, null)

    {isStale, reason} = saveRestore.isRestoredMarkdownStale
      htmlCommentText: null
      htmlExtendedText: 'yes'
      storedJson: 
        comment: null
        extended: 'yes'
    test.strictEqual(isStale, false, 'server extended = present; stored extended = yes')
    test.strictEqual(reason, null)

    {isStale, reason} = saveRestore.isRestoredMarkdownStale
      htmlCommentText: null
      htmlExtendedText: 'yes'
      storedJson: 
        comment: null
        extended: 'yes'
      draftId: '42'
    test.strictEqual(isStale, false, 'server extended = present; stored extended = yes; draft = yes')
    test.strictEqual(reason, null)


  #####################
  #
  # Saved JSON is restored; differs from what we got from the server
  # e.g., we got extended only server had comment only
  #
  QUnit.test 'stored JSON -- restored JSON differs from server', (test) ->
    test.expect 8

    {isStale, reason} = saveRestore.isRestoredMarkdownStale
      htmlCommentText: 'yes'
      htmlExtendedText: null
      storedJson: 
        comment: null
        extended: null
    test.strictEqual(isStale, true, 'server: comment; stored: null/null')
    test.strictEqual(reason, 'other')

    {isStale, reason} = saveRestore.isRestoredMarkdownStale
      htmlCommentText: 'yes'
      htmlExtendedText: null
      storedJson: 
        comment: null
        extended: null
      draftId: '42'
    test.strictEqual(isStale, true, 'server: comment; stored: null/null; draft = yes')
    test.strictEqual(reason, 'other')

    {isStale, reason} = saveRestore.isRestoredMarkdownStale
      htmlCommentText: 'yes'
      htmlExtendedText: null
      storedJson: 
        comment: null
        extended: 'yes'
    test.strictEqual(isStale, true, 'server: comment; stored: extended')
    test.strictEqual(reason, 'other')

    {isStale, reason} = saveRestore.isRestoredMarkdownStale
      htmlCommentText: 'yes'
      htmlExtendedText: null
      storedJson: 
        comment: null
        extended: 'yes'
      draftId: '42'
    test.strictEqual(isStale, true, 'server: comment; stored: extended; draft = yes')
    test.strictEqual(reason, 'other')

    # There are many other possibilities, but I don't think we need to test them all...

  #####################
  #
  # Recent posts Markdown cache (for editing within 5 minutes)
  #
  QUnit.test 'identify edit pages', (test) ->
    test.expect 4
    test.strictEqual(saveRestore.isEditPage('/edit-comment.mefi'), true)
    test.strictEqual(saveRestore.isEditPage('/contribute/edit-comment.mefi?comment_id=123'), true)
    test.strictEqual(saveRestore.isEditPage('/edit-comment.cfm#top'), true)
    test.strictEqual(saveRestore.isEditPage('/12345/Some-Thread'), false)

  QUnit.test 'save and find recent markdown for editing', (test) ->
    test.expect 4
    localStorage = makeSessionStorage()
    now = 1000000

    saveRestore.saveRecentMarkdown
      htmlText: 'This is <em>italic</em> and <strong>bold</strong>.'
      mdText: 'This is *italic* and **bold**.'
      localStorage: localStorage
      now: now

    found = saveRestore.findRecentMarkdown
      htmlText: 'This is <em>italic</em> and <strong>bold</strong>.'
      localStorage: localStorage
      now: now + 60 * 1000
    test.strictEqual(found, 'This is *italic* and **bold**.', 'exact HTML match restores Markdown')

    foundNormalized = saveRestore.findRecentMarkdown
      htmlText: "  This is <em>italic</em> and <strong>bold</strong>.\r\n"
      localStorage: localStorage
      now: now + 60 * 1000
    test.strictEqual(foundNormalized, 'This is *italic* and **bold**.', 'normalized whitespace/CRLF match restores Markdown')

    notFound = saveRestore.findRecentMarkdown
      htmlText: 'Some other comment HTML'
      localStorage: localStorage
      now: now + 60 * 1000
    test.strictEqual(notFound, null, 'non-matching HTML returns null')

    # Updating on edit replaces old HTML with new HTML
    saveRestore.saveRecentMarkdown
      htmlText: 'This is <em>edited</em>.'
      mdText: 'This is *edited*.'
      previousHtmlText: 'This is <em>italic</em> and <strong>bold</strong>.'
      localStorage: localStorage
      now: now + 120 * 1000

    foundEdited = saveRestore.findRecentMarkdown
      htmlText: 'This is <em>edited</em>.'
      localStorage: localStorage
      now: now + 180 * 1000
    test.strictEqual(foundEdited, 'This is *edited*.', 'subsequent edit finds updated Markdown')

  QUnit.test 'prune cached markdown older than 5 minutes', (test) ->
    test.expect 5
    localStorage = makeSessionStorage()
    fiveMin = saveRestore.getRecentPostsTtlMs()
    t0 = 1000000

    saveRestore.saveRecentMarkdown
      htmlText: 'Old comment'
      mdText: '**Old** comment'
      localStorage: localStorage
      now: t0

    # At exactly 5 minutes, still valid
    test.strictEqual(
      saveRestore.findRecentMarkdown
        htmlText: 'Old comment'
        localStorage: localStorage
        now: t0 + fiveMin
      '**Old** comment'
      'record at exactly 5 minutes is still available'
    )

    # Posting a new message after > 5 minutes deletes the expired record
    saveRestore.saveRecentMarkdown
      htmlText: 'New comment'
      mdText: '**New** comment'
      localStorage: localStorage
      now: t0 + fiveMin + 1

    test.strictEqual(
      saveRestore.findRecentMarkdown
        htmlText: 'Old comment'
        localStorage: localStorage
        now: t0 + fiveMin + 1
      null
      'expired record was pruned when posting new message'
    )
    test.strictEqual(
      saveRestore.findRecentMarkdown
        htmlText: 'New comment'
        localStorage: localStorage
        now: t0 + fiveMin + 1
      '**New** comment'
      'fresh record is retained'
    )

    # After the new record also expires, pruning removes the storage key completely
    test.strictEqual(
      saveRestore.findRecentMarkdown
        htmlText: 'New comment'
        localStorage: localStorage
        now: t0 + (2 * fiveMin) + 2
      null
      'expired record is not returned on edit'
    )
    test.strictEqual(localStorage.length, 0, 'storage key is removed when all records expire')

  QUnit.test 'schedule next expiry time and isolate origins', (test) ->
    test.expect 5
    fiveMin = saveRestore.getRecentPostsTtlMs()
    t0 = 1000000

    records = []
    records = saveRestore.upsertRecentRecord records,
      htmlText: 'Hello'
      mdText: '**Hello**'
      origin: 'https://www.metafilter.com'
      now: t0

    records = saveRestore.upsertRecentRecord records,
      htmlText: 'Hello'
      mdText: '*Hello*'
      origin: 'https://ask.metafilter.com'
      now: t0 + 60000

    test.strictEqual(
      saveRestore.findMatchingRecentMarkdown(records,
        htmlText: 'Hello'
        origin: 'https://www.metafilter.com'
        now: t0 + 65000
      ).markdown
      '**Hello**'
      'matches record for www.metafilter.com'
    )

    test.strictEqual(
      saveRestore.findMatchingRecentMarkdown(records,
        htmlText: 'Hello'
        origin: 'https://ask.metafilter.com'
        now: t0 + 65000
      ).markdown
      '*Hello*'
      'matches record for ask.metafilter.com'
    )

    # Next expiry is based on the earliest non-expired record (+1s buffer)
    test.strictEqual(
      saveRestore.getNextRecentExpiryTime(records, t0 + 65000)
      t0 + fiveMin + 1000
      'next expiry targets the earliest record'
    )

    # After the first record expires, next expiry advances to the second record
    test.strictEqual(
      saveRestore.getNextRecentExpiryTime(records, t0 + fiveMin + 1000)
      t0 + 60000 + fiveMin + 1000
      'next expiry advances after earliest record expires'
    )

    # After all records expire, no alarm is needed
    test.strictEqual(
      saveRestore.getNextRecentExpiryTime(records, t0 + 60000 + fiveMin + 1000)
      null
      'returns null when no fresh records remain'
    )



  # Tests to write:
  # - Submitting a comment cleans up stray storage
  # - Simulate doing two previews of comments / posts
  # - Ensure that mdCommentText and mdExtendedText get sanitized to "", even if they were null or undefined
  # - Stale markdown: If the page gave us HTML, do we have markdown to match it?
  # - Nothing happens when calling from unsupported URLs
  # - Add URL queries to 'categorize urls'
  #   + Even though in the wild they're only accessed via POST, not GET, it would
  #     be good future-proofing.

)()
