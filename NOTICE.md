# 使っている物の許諾 / Licenses

FDTM のソース（このリポジトリの `src/`・`mk/`・`packaging/` と、`fdtp/` に取り込んだ FDTP）は、同じ作者が書いた物で、全体を GNU Affero General Public License v3.0 以降（AGPL-3.0-or-later）で配布します。全文は [LICENSE](LICENSE) です。FDTP の側の許諾は [fdtp/NOTICE.md](fdtp/NOTICE.md) にあります。

FDTM's source (`src/`, `mk/`, `packaging/` here and FDTP under `fdtp/`) is by the same author and distributed as a whole under the GNU Affero General Public License v3.0 or later (AGPL-3.0-or-later); the full text is [LICENSE](LICENSE). FDTP's side: [fdtp/NOTICE.md](fdtp/NOTICE.md).

アイコンの大きい絵（`packaging/macos/art/pomeranian.png`）は、作者が画像生成（Google の Gemini）で描かせた物で、FDTM と同じ許諾です。

The large picture of the icon (`packaging/macos/art/pomeranian.png`) was made by the author with image generation (Google's Gemini) and is under FDTM's license.

FDTM.app の `Contents/share/fdtp/book/` にある装丁本モードの画像（紙・表紙・栞）は、作者が用意した画像で、AGPL の対象ではありません。使用・再配布は FDTP・FDTM の一部として使用・再配布する場合に限ります。

The book mode's pictures in `Contents/share/fdtp/book/` of FDTM.app (paper, covers, bookmarks) were prepared by the author and are not under the AGPL; they may be used and redistributed only as part of FDTP or FDTM.

## FDTM.app に同梱しているライブラリ / Libraries bundled in FDTM.app

配布する `FDTM.app` の `Contents/Frameworks` には、次のライブラリ（Homebrew の物）を入れています。それぞれの許諾の全文は `FDTM.app/Contents/Resources/licenses/` にあります。

The `Contents/Frameworks` of the distributed `FDTM.app` holds these libraries (Homebrew's); the full text of each license is in `FDTM.app/Contents/Resources/licenses/`.

| 物 / Library | 用途 / Use | 許諾 / License | ソース / Source |
|---|---|---|---|
| OpenSSL 3（libssl・libcrypto） | LocalSend の TLS・証明書（`fdtp-localsend`） / LocalSend's TLS and certificates | Apache-2.0 | https://www.openssl.org/source/ |
| libjpeg-turbo（libjpeg） | JPEG | IJG・BSD-3-Clause・zlib | https://libjpeg-turbo.org/ |
| libpng | PNG | libpng License v2 | http://www.libpng.org/pub/png/libpng.html |
| giflib | GIF | MIT | https://giflib.sourceforge.net/ |
| libwebp（libwebp・libsharpyuv） | WebP | BSD-3-Clause | https://chromium.googlesource.com/webm/libwebp |
| FreeType | 装丁本モードのフォントの描画 / the book mode's font rendering | FreeType License（FTL） | https://freetype.org/ |
| HarfBuzz | 装丁本モードの文字の組版（縦書き） / the book mode's text shaping (vertical) | MIT | https://harfbuzz.github.io/ |
| GLib（libglib） | HarfBuzz が使う / used by HarfBuzz | LGPL-2.1-or-later | https://gitlab.gnome.org/GNOME/glib |
| graphite2 | HarfBuzz が使う / used by HarfBuzz | LGPL-2.1-or-later（または MPL・GPL の選択 / or MPL or GPL） | https://github.com/silnrsi/graphite |
| PCRE2 | GLib が使う / used by GLib | BSD-3-Clause | https://www.pcre.org/ |
| gettext（libintl） | GLib が使う / used by GLib | LGPL-2.1-or-later | https://www.gnu.org/software/gettext/ |
| Brotli | FreeType が使う（WOFF2） / used by FreeType (WOFF2) | MIT | https://github.com/google/brotli |

This software is based in part on the work of the Independent JPEG Group.

## 同梱しない物 / Not bundled

| 物 / Library | 用途 / Use | 許諾 / License |
|---|---|---|
| libheif（任意 / optional, `brew install libheif`） | HEIC。開く時に読むだけ（dlopen） / read when a HEIC file is opened | LGPL-3.0-or-later |
| macOS（Cocoa・QuartzCore・Carbon） | 窓・入力 / the window and input | Apple の許諾 / Apple's |
| ヒラギノ明朝 ProN（macOS に入っているフォント / the font in macOS） | 装丁本モードの本文表示 / the book mode's text（実行時に読み込むのみ。同梱しない / read at run time, not bundled） | Apple の許諾 / Apple's |
