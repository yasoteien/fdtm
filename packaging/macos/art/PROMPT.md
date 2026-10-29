# pomeranian.png（FDTM のアイコンの 256・512・1024 用）

2026-10-29、agy-bridge の /nanobanana（Gemini 3.8 Flash (High) 経由）で 3 案を描かせ、Claude が見て A を選んだ（座って上を見上げ、舌を出して笑い、背中の巻き尾も見える全身）。B は 3/4 の向きの立ち姿、C は顔と胸のバストアップ。元は 1024×1024 の JPEG で、`sips -s format png` で PNG にした。字は描かせず、gen_icns.py がドットの「FD」「TM」を重ねる。地の紺は #000055 ではなく (9,22,79) 前後なので、gen_icns.py が #000055 へ寄せる。

送ったプロンプト（ImageName は fdtm_pom_a / fdtm_pom_b / fdtm_pom_c）:

```
共通の内容（JSON をそのまま文脈として読んでください）:
{
  "subject": "a single white Pomeranian puppy, looking up toward the upper left, mouth open in a happy smile with a small pink tongue out",
  "features": ["round apple-shaped head", "big round shiny black eyes", "short small muzzle with a black button nose", "small triangular ears standing upright and set apart", "thick fluffy ruff of fur on the chest", "plume tail curled over the back, visible"],
  "style": "Japanese anime illustration, clean bold outlines, soft cel shading, cute, readable at small icon sizes",
  "framing": "the whole dog from the front, sitting, centred, filling about 80 percent of a square canvas",
  "background": "one flat solid color #000055 (dark navy) everywhere behind the dog, no gradient, no floor, no shadow, no other objects",
  "fix_instructions": "absolutely no text, no letters, no logo, no watermark, no border, no frame"
}

3 枚の違い:
- fdtm_pom_a: 上の通り。
- fdtm_pom_b: 少し斜め（3/4）の向きで、上を見上げる。
- fdtm_pom_c: 顔と胸の飾り毛から上だけの大きめの構図（バストアップ）、上を見上げて舌を出す。
```

特徴の出典: ユーザーの写真（上を見て舌を出す白いポメラニアン）と https://www.sbiprism.co.jp/column/column_92.html
