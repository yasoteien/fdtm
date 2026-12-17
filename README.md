日本語 | [English](README.en.md)

# FDTM — File & Directory Tool for macOS

<p align="center"><img src="docs/images/icon.png" alt="FDTM" width="256"></p>

<p align="center">
<b>Mac を母艦に、ポメラ・iPhone と両方向でファイルを送り合えるファイラー</b>
</p>

FDTM は、ポメラ DM250 用のファイラー [FDTP](https://github.com/yasoteien/fdtp) の macOS 版です。PC-98 で広く使われたファイラー FD 3.13 の画面とキー操作はそのままに、Mac らしいマウスの操作を足しました。

- FD のキーで動くファイラー（コピー・移動・削除・名前の変更・ツリー・書庫など）
- Finder と同じクリック・ドラッグ＆ドロップ
- 装丁本モード（1.20 から）: 原稿やカクヨムのバックアップの zip、`Pomera_memo` をコピーしたフォルダを、縦書きの本として読めます（フォントは macOS のヒラギノ明朝）。出版社向けの Word ファイルへの書き出しもできます
- LocalSend で、iPhone・ポメラ（FDTP）・Windows とファイルを送り合える。相手がブラウザで受け取る事もできる
- テキスト・画像は FDTM の中で見る（iPhone の写真の HEIC は、Homebrew の libheif を入れると開ける: `brew install libheif`）。PDF・Word・Excel・PowerPoint は Mac のアプリで開く

本体のプログラムは FDTP と同じ物です（このリポジトリの `fdtp/` に FDTP を取り込んでいます）。FDTM の分は Mac の窓の部分だけです。

## 動く環境

- Apple シリコン（M1 以降）の Mac
- macOS 27 以降（同梱のライブラリがこの版に合わせて作られているため）

## 入れ方

1. [Releases](../../releases) から `FDTM-<版>-macOS.zip` を落とし、開きます。
2. 中の `FDTM.app` を「アプリケーション」フォルダへ移します。
3. 初めて開く時だけ、次の手順が要ります。FDTM は Apple の公証を受けていない（署名が自前の ad-hoc の）ため、そのまま開くと「開発元を確認できない」と止められます。
   - `FDTM.app` を右クリック（Control+クリック）して「開く」を選び、出てきた確認で「開く」を押します。
   - それでも開けない時は、システム設定 > プライバシーとセキュリティ の下の方にある「"FDTM"は開発元を確認できないため…」の横の「このまま開く」を押します。

2 回目からは、ふつうにダブルクリックで開けます。

### 初めて使う時に macOS が聞く事

| いつ | 出る確認 | 押すボタン |
|---|---|---|
| デスクトップ・書類・ダウンロードなどを初めて開いた時 | 「"FDTM"から"デスクトップ"フォルダ内のファイルへのアクセス権を求められています」 | 許可 |
| LocalSend で初めて受け取る・ブラウザで渡す時 | 「"fdtp-localsend" へのネットワーク受信接続を許可しますか」（ファイアウォールが入っている時） | 許可 |

あとから変える時は、システム設定 > プライバシーとセキュリティ の「ファイルとフォルダ」と、システム設定 > ネットワーク > ファイアウォール > オプション です。送るだけなら、ファイアウォールの許可は要りません。

## 使い方

### キー

FDTP・FD 3.13 と同じです。`h` か `?` でキーの一覧が出ます。

- **Option が FD の Alt** です（Option+l で LocalSend など）。
- Cmd のキーは Mac の物です: Cmd+N 新しいウインドウ、Cmd+Q 終了、Cmd+M しまう、Cmd+Ctrl+F フルスクリーン。
- 日本語入力は Mac の入力ソースを使います（名前の変更などの 1 行の入力は英数字だけです）。

### マウス

| 操作 | 何が起きるか |
|---|---|
| クリック | その行を選ぶ（他の＊印は外れる） |
| Cmd+クリック | ＊印を付ける・外す |
| Shift+クリック | 前にクリックした行からの範囲に＊印 |
| ダブルクリック | 開く（Return と同じ） |
| ホイール | 上下に動く |

ディレクトリには＊印を付けません（FD と同じ）。

### ドラッグ＆ドロップ

- **FDTM から出す**: 行をドラッグして、Finder・デスクトップ・別の FDTM の窓へ。＊印の付いた行をドラッグすると、＊印の物を全部まとめて運びます。
- **FDTM へ入れる**: Finder・デスクトップ・別の FDTM から、FDTM の窓へ。ディレクトリの行の上に落とすとその中へ、それ以外の所に落とすと、その窓のディレクトリへ入ります。
- 同じディスクの中なら移動、別のディスクならコピーです。Option を押しながらならコピー、Cmd を押しながらなら移動（Finder と同じ）。
- 窓を 2 つ並べて使う時は、Cmd+N で新しいウインドウを開きます。新しい窓は画面の右端に開くので、左の窓の見えている所へ落とせます。

FDTM はほかのアプリ（Finder・LocalSend など）がフォルダを変えた時も、2 秒ほどで一覧を読み直します。

### LocalSend（Option+l）

[LocalSend](https://localsend.org/) と同じやり方で、同じ Wi-Fi（自宅の LAN や、iPhone のインターネット共有）にいる機器とファイルを送り合えます。相手は LocalSend の公式アプリ（iPhone・Android・Windows・Mac・Linux）か、ポメラの FDTP です。

- **(S)送る**: ＊印の物（無ければカーソルの物）を、見つかった相手から選んで送ります。ディレクトリは zip にして送ります。相手が PIN を使っていれば聞かれます。
- **(R)受け取る**: 開いている窓のディレクトリに受け取ります。受け取るたびに新しい PIN を大きく出し、送り手の名前と大きさを見せて、受け取るかを聞きます。
- **(B)ブラウザで渡す**: 相手に LocalSend が無くても、相手のブラウザ（iPhone の Safari など）で受け取れます。画面に出る URL と PIN を相手に伝えます。暗号化されないので、自宅など信頼できる LAN だけで使ってください。

同じネットワークにいる人には、この Mac の名前が見えます。名前は設定の `LOCALSEND_ALIAS` で変えられます（空ならコンピュータの名前）。

#### 公式の LocalSend アプリと一緒に使う時

Mac で公式の LocalSend アプリが動いている時は、受け取りは公式アプリに任せ、FDTM は送るだけにします（受け付けの番号 53317 を取り合わないため）。FDTM が受け取っている途中で公式アプリが起きた時は、どちらで受け取るかを聞きます。

いつも同じにしたい時は、設定（`z`）か `~/.fdtprc` の `LOCALSEND_OFFICIAL` を変えます。

| 値 | 動き |
|---|---|
| `ask`（既定） | 公式アプリが動いていれば送るだけ。途中で起きたら聞く |
| `fdtm` | 聞かずに、いつも FDTM で受け取る |
| `official` | 聞かずに、いつも公式アプリに任せる |

### 設定

設定は FDTP と同じ `~/.fdtprc` です。`z` で設定の画面を開けます。

## ソースから作る

Xcode の Command Line Tools と、[Homebrew](https://brew.sh/) の次の物が要ります。

```bash
brew install jpeg-turbo libpng giflib webp openssl@3
```

```bash
git clone --recursive https://github.com/yasoteien/fdtm.git
cd fdtm
make        # build/FDTM.app
make zip    # build/FDTM-<版>-macOS.zip
make check  # FDTP の試験
```

`make` は、Homebrew のライブラリを `FDTM.app/Contents/Frameworks` に写し、それを指すように書き換えます。できた `FDTM.app` は Homebrew の無い Mac でも動きます。

## 許諾

FDTM は GNU Affero General Public License v3.0 以降（AGPL-3.0-or-later）で配布します。全文は [LICENSE](LICENSE) です。同梱のライブラリ（OpenSSL など）の許諾は [NOTICE.md](NOTICE.md) にあります。
