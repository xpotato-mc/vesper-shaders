# Vesper（宵）

![Vesper Shaders — 宵のロゴと夕暮れのゲーム画面](docs/brand/vesper-banner.svg)

[![Release](https://img.shields.io/github/v/release/xpotato-mc/vesper-shaders)](https://github.com/xpotato-mc/vesper-shaders/releases/latest) [![Vesper](https://github.com/xpotato-mc/vesper-shaders/actions/workflows/build.yml/badge.svg?branch=main)](https://github.com/xpotato-mc/vesper-shaders/actions/workflows/build.yml) [![Iris](https://img.shields.io/badge/Iris-Minecraft_Java_1.21.1-44547a)](https://irisshaders.dev/) [![License](https://img.shields.io/badge/License-All_Rights_Reserved-555)](LICENSE)

Vesper は Minecraft Java Edition 1.21.1 のオーバーワールド向けに作った Iris シェーダーです。同じ建物でも、灯りのついた部屋には家具が浮かび、隣の空き部屋は暗いまま。雨の夜には、色ガラス越しの灯りが運河の水面を染めます。

[開発ロードマップと0.2.1の観測手順](ROADMAP.md) · 下記は公開済みの配布版です。

## ダウンロード

| ダウンロード | 主な効果 | 導入先 |
|---|---|---|
| [Vesper Shaders 0.1.1](https://github.com/xpotato-mc/vesper-shaders/releases/download/v0.1.1/Vesper-Shaders-v0.1.1-mc1.21.1.zip) | 光と影、空、水面の反射 | `shaderpacks`（Iris が必要） |
| [Vesper Particles 0.1.0](https://github.com/xpotato-mc/vesper-shaders/releases/download/v0.1.0/Vesper-Particles-v0.1.0-mc1.21.1.zip) | 雨の跳ね、水しぶき、泡、しずく | `resourcepacks`（単独で使用可） |
| [Vesper Pacing 0.1.0-alpha.3](https://github.com/xpotato-mc/vesper-shaders/releases/tag/pacing-v0.1.0-alpha.3)（試験版） | フレームの表示間隔を整える | `mods`（クライアントのみ） |

必要なものだけを導入できます。シェーダーとリソースパックの ZIP は展開せずに入れてください。

[シェーダーのリリースノート](https://github.com/xpotato-mc/vesper-shaders/releases/tag/v0.1.1) · [画質設定と天体観測](docs/sky.md)

### シェーダーの導入

1. Minecraft 1.21.1 用の [Iris](https://irisshaders.dev/) と対応する Sodium を導入し、一度ゲームを起動します。Principia の MOD は不要です。
2. ビデオ設定から Iris のシェーダーパック画面を開き、パックフォルダーを開きます。`Vesper-Shaders-v0.1.1-mc1.21.1.zip` を展開せずに `shaderpacks` に入れます。
3. 一覧から Vesper を選んで適用します。最初は「標準」で、水辺から空を見上げてみてください。雲と水面の波が動き、夕方になると両方が橙色に染まります。

### リソースパックの導入

Vesper Particles は Minecraft Java Edition 1.21.1 の標準機能で使えます。Iris やシェーダーは不要です。

1. 「設定」→「リソースパック」からパックフォルダーを開きます。
2. `Vesper-Particles-v0.1.0-mc1.21.1.zip` を入れ、一覧で有効にして「完了」を押します。

雨が地面で跳ねる様子や、鍾乳石から落ちるしずくを見てみてください。水中では泡や浮遊物の一部を透明にして、視界を遮る粒を減らしています。粒子の生成数や動きは変わりません。

### Vesper Pacing の導入（任意）

Java 21 以上で、使用中のローダーに合う JAR を **1つだけ** `mods` に入れます。旧版は先に外してください。シェーダーなしでも使えます。

- [NeoForge 版](https://github.com/xpotato-mc/vesper-shaders/releases/download/pacing-v0.1.0-alpha.3/Vesper-Pacing-0.1.0-alpha.3-neoforge-1.21.1.jar)　NeoForge 21.1.268 で Iris と Sodium を併用して確認しました。
- [Fabric 版](https://github.com/xpotato-mc/vesper-shaders/releases/download/pacing-v0.1.0-alpha.3/Vesper-Pacing-0.1.0-alpha.3-fabric-1.21.1.jar)　Fabric Loader 0.19.5 以上が必要です。Fabric API は不要です。Fabric での Iris 併用は未検証です。

起動引数は不要です。ビデオ設定で垂直同期をオフにし、最大フレームレートを選ぶと、プレイ中の上限変更にも追従します。無制限または垂直同期オンの場合は Minecraft の標準制御に戻ります。

**144 FPS にする例**　ゲーム側の上限を 150 FPS に設定し、初回起動後に `config/vesper-pacing.properties` の `maxFps=0` を `maxFps=144` に変更して再起動します。ゲーム側とファイル側の上限のうち、低い方が適用されます。[設定の詳細と旧版からの移行](https://github.com/xpotato-mc/vesper-shaders/releases/tag/pacing-v0.1.0-alpha.3)

## 一室だけ明かりをつける

![夜の集合住宅。灯りがともった部屋と暗い部屋が階ごとに並ぶ](docs/images/night.jpg)

| 消灯 | 点灯 |
|---|---|
| ![中央の部屋の照明を消した状態](docs/images/unlit.jpg) | ![中央の部屋の壁と本棚が照らされた状態](docs/images/lit.jpg) |

視点と時刻を固定して、中央の一室だけにシーランタンを設置しました。窓から光源が直接見えないよう、天井の梁の奥に隠しています。室内の壁と本棚、その上下左右の窓を見比べてみてください。設置光源の遮蔽は「高画質」「最高画質」で有効になります。

## 雨のネオン街

![雨の夜、赤と青の看板が運河の両岸に並び、水面に映る](docs/images/neon.jpg)

色ガラスの奥にシーランタンを並べ、ネオン看板に見立てました。雨の中、赤と青の光が運河に映ります。

## 夜明けと夕暮れ

![朝日に染まる雲と桜の間から見上げる鳥居](docs/images/dawn.jpg)

![夕暮れの海を渡る吊り橋](docs/images/sunset.jpg)

## 天窓から見る日食と月食

| 日食 | 月食 |
|---|---|
| ![天窓の奥で細い弧を残す太陽](docs/images/solar.jpg) | ![同じ天窓の奥に浮かぶ赤銅色の月](docs/images/lunar.jpg) |

日食と月食の前後は、ゲーム内の時刻を少しずつ進めると欠け方が変わります。[観測用の時刻と設定](docs/sky.md#動作確認)を使うと、試験用ワールドでも観測できます。

## 光と水の見え方

![色ガラスの窓から斜めに差し込む光と、床に伸びる赤や橙の光](docs/images/glass.jpg)

色ガラスを通った日差しが床を染めます。太陽が動くと明るい場所も移ります。洞窟では、天井の隙間から差す光の強さを「光と影」から調整できます。

![桜の枝の下から見上げた朱色の鳥居と、柱を映す水面](docs/images/red.jpg)

水面を浅い角度で見ると映り込みが強まり、上からのぞくと水底が透けて見えます。夜は雲の厚さに応じて、水面に映る月や星も暗くなります。

ゲーム画面はすべて専用ワールドで撮影したゲーム画面です。撮影時は 1920×1080、最高画質、洞窟の光の筋の強さ 1.25。日食は画角 4.5°、月食は 14° に撮影用カメラで拡大しました。掲載用に一部を縮小し、JPEG に変換しています。

## 画質を選ぶ

| プリセット | 主な違い |
|---|---|
| 軽量 | 光の筋や水底の集光模様を省き、影の距離を 64 ブロックに抑えます。 |
| 標準 | 光の筋、接地部分の陰影、明るい部分のにじみが加わります。 |
| 高画質 | 水面に画面内の建物や木が映ります。設置光源の遮蔽も有効になります。 |
| 最高画質 | 画面内の色から間接光を推定し、影の距離を 160 ブロックに広げます。 |

画面外の建物は水面に映らないことがあります。設置光源の遮蔽は試験機能で、光源が密集した建物や部分ブロックでは光が漏れる場合があります。ワールドの光量やモブの出現条件は変わりません。

## 開発と検証

JDK 21 で `./gradlew clean check lightProbe vesper vesperParticles` を実行します。Windows では `gradlew.bat` を使います。配布用 ZIP と診断用の [LightProbe](shaderpacks/LightProbe/README.md) が `build/distributions` に生成されます。

- [フレーム時間の計測と最適化方針](docs/performance.md)
- [照明・色調・天体の設計](docs/lighting.md)
- [瞬間光源の設計](docs/transient-light.md)（Java の比較試験用。配布パックには含まれません）

## ブランド素材

[アイコン・ロゴ・バナーのSVG原本と書き出し画像](docs/brand/README.md)を用意しています。

## 利用条件

[All Rights Reserved](LICENSE)。個人での利用と私的な改変が可能です。未改変の公式 ZIP は元のファイル名と告知を保ち、クレジットに [Vesper by Xpotato1024](https://github.com/xpotato-mc/vesper-shaders) を明記するなど、ライセンスの条件に従って MOD パックに同梱できます。単体での再配布やミラーは許可していません。
