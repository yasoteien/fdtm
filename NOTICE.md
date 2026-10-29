# 使っている物の許諾 / Licenses

FDTM のソース（このリポジトリの `src/`・`mk/`・`packaging/` と、`fdtp/` に取り込んだ FDTP）は、同じ作者が書いた物で、全体を GNU Affero General Public License v3.0 以降（AGPL-3.0-or-later）で配布します。全文は [LICENSE](LICENSE) です。FDTP の側の許諾は [fdtp/NOTICE.md](fdtp/NOTICE.md) にあります。

FDTM's source (`src/`, `mk/`, `packaging/` here and FDTP under `fdtp/`) is by the same author and distributed as a whole under the GNU Affero General Public License v3.0 or later (AGPL-3.0-or-later); the full text is [LICENSE](LICENSE). FDTP's side: [fdtp/NOTICE.md](fdtp/NOTICE.md).

アイコンの大きい絵（`packaging/macos/art/pomeranian.png`）は、作者が画像生成（Google の Gemini）で描かせた物で、FDTM と同じ許諾です。

The large picture of the icon (`packaging/macos/art/pomeranian.png`) was made by the author with image generation (Google's Gemini) and is under FDTM's license.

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

This software is based in part on the work of the Independent JPEG Group.

## 同梱しない物 / Not bundled

| 物 / Library | 用途 / Use | 許諾 / License |
|---|---|---|
| libheif（任意 / optional, `brew install libheif`） | HEIC。開く時に読むだけ（dlopen） / read when a HEIC file is opened | LGPL-3.0-or-later |
| macOS（Cocoa・QuartzCore・Carbon） | 窓・入力 / the window and input | Apple の許諾 / Apple's |
