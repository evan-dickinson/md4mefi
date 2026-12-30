Markdown for MeFi
=================
A browser plugin that lets you use Markdown in your comments and posts on Metafilter.com. More info, and installation, on the [Markdown for MeFi site][md4mefi].

Development
===========
If you just want to use the plugin, see the link above. If you want to change the source code, follow these instructions.

You'll need to install [npm][], [bower][], and [gulp][] first. Run `npm install` and `npx bower install` to install the dependencies. After that, run `npx gulp default` to build the extensions. (There's also `npx gulp watch` to rebuild automatically.)

Cross-platform Manifest V3 source code lives in the `lib/` directory, with browser-specific `manifest.json` metadata in `chrome/` (also used for Safari via `xcrun safari-web-extension-converter chrome/`) and `firefox/`.

Most of the packages are installed through npm. We use bower for [qunit][], because the qunit that comes with npm doesn't include CSS files.

[md4mefi]: http://evan-dickinson.github.io/md4mefi/
[npm]: https://www.npmjs.com
[gulp]: http://gulpjs.com
[bower]: http://bower.io
[qunit]: http://qunitjs.com



