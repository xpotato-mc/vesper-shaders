# Vesper（宵）

![Vesper Shaders — 宵のロゴと夕暮れのゲーム画面](docs/brand/vesper-banner.svg)

[![Release](https://img.shields.io/github/v/release/xpotato-mc/vesper-shaders)](https://github.com/xpotato-mc/vesper-shaders/releases/latest) [![Vesper](https://github.com/xpotato-mc/vesper-shaders/actions/workflows/build.yml/badge.svg?branch=main)](https://github.com/xpotato-mc/vesper-shaders/actions/workflows/build.yml) [![Iris](https://img.shields.io/badge/Iris-Minecraft_Java_1.21.1-44547a)](https://irisshaders.dev/) [![License](https://img.shields.io/badge/License-All_Rights_Reserved-555)](LICENSE)

Vesper は Minecraft Java Edition 1.21.1 のオーバーワールド向けに作った Iris シェーダーです。同じ建物でも、灯りのついた部屋には家具が浮かび、隣の空き部屋は暗いまま。雨の夜には、色ガラス越しの灯りが運河の水面を染めます。

正式版 [0.4.0](https://github.com/xpotato-mc/vesper-shaders/releases/tag/v0.4.0) では、風によるうねり、波頭の白波、滝を流れ落ちる泡を追加しました。浅瀬では水底に集まる光が波に合わせて動き、潜ると深さや周囲の明るさに応じて景色の色が変わります。

## 水面と水中

水面下で真上を向くと、屈折した空と、その周囲に映る水底が見えます。斜め上を向いたときに岸の近くの幹も見たい場合は、画質を「高画質」以上にしてください。近くの一部の立方体ブロックを使って、直接見えない部分を補います。Iris のカスタム画像機能と「設置光源の遮蔽（試験）」「画面外の水底反射」が必要です。遠景や複雑な形状では、映り込みが途切れることがあります。

滝の泡は落下中の水に合わせて流れます。落下水を判別できない環境向けに「すべての水側面を滝として描画」も用意しています。水槽の側面にも泡が出るため、初期設定はオフです。

太陽の周囲の光と逆光時の明るさを調整しました。木や崖に遮られた光芒は、視線上の各点から太陽方向の影を調べ、遮られた区間だけを暗くします。

## 風と雨の連携

NeoForge 版の [Weather 0.1.6](https://github.com/xpotato-mc/principia-weather/releases/tag/v0.1.6) と [Ambience 0.2.1](https://github.com/xpotato-mc/principia-ambience/releases/tag/v0.2.1) を併用すると、地平線近くの雲の厚みと雲の下に広がる雨域の濃淡が方角ごとに変化します。雲の描画を有効にしてください。地上の降水は従来どおりです。連携MODがない環境では通常の空を描画します。

[開発ロードマップと天体の観測手順](ROADMAP.md)

## 陽炎とホタルの反射

Vesper と [Principia Ambience 0.2.1](https://github.com/xpotato-mc/principia-ambience/releases/tag/v0.2.1) を併用すると、水辺のホタルが波に合わせて水面に映ります。Iris で水面描画を有効にし、Ambience の「ホタル」をオンにしてください。水中や滝の側面には反射を描きません。Vesper Particles は不要です。

焚き火・松明・火ブロック・点火中の通常のかまどの上では、背景が熱気で揺らぎます。Iris で Vesper を選び、Ambience の「設定 → Ambience → 描画 → 陽炎」をオンにしてください。専用の連携 ZIP は不要です。カメラから9ブロック以内で近い順に最大4か所が対象です。壁の向こうにある火元も4枠に含まれます。水中では歪みを止め、奥行きが急変する輪郭では歪みを抑えます。Ambience がない場合は陽炎を描きません。

## ダウンロード

| ダウンロード | 主な効果 | 導入先 |
|---|---|---|
| [Vesper Shaders 0.4.0](https://github.com/xpotato-mc/vesper-shaders/releases/download/v0.4.0/vesper-shaders-1.21.1-0.4.0.zip) | 光と影、月面の起伏、流星群・彗星・オーロラ、水面の反射 | `shaderpacks`（Iris が必要） |
| [Vesper Particles 0.4.0](https://github.com/xpotato-mc/vesper-shaders/releases/download/v0.4.0/vesper-particles-1.21.1-0.4.0.zip) | 雨の跳ね、水しぶき、泡、しずく | `resourcepacks`（単独で使用可） |
| [Vesper Pacing 0.1.0](https://github.com/xpotato-mc/vesper-shaders/releases/tag/pacing-v0.1.0) | フレームの表示間隔を整える | `mods`（クライアントのみ） |

必要なものだけを導入できます。シェーダーとリソースパックの ZIP は展開せずに入れてください。

[シェーダーのリリースノート](https://github.com/xpotato-mc/vesper-shaders/releases/tag/v0.4.0) · [画質設定と天体観測](docs/sky.md)

### シェーダーの導入

1. Minecraft 1.21.1 用の [Iris](https://irisshaders.dev/) と対応する Sodium を導入し、一度ゲームを起動します。
2. ビデオ設定から Iris のシェーダーパック画面を開き、パックフォルダーを開きます。`vesper-shaders-1.21.1-0.4.0.zip` を展開せずに `shaderpacks` に入れます。
3. 一覧から Vesper を選んで適用します。最初は「標準」で、水辺から空を見上げてみてください。雲と水面の波が動き、夕方になると両方が橙色に染まります。

### リソースパックの導入

Vesper Particles は Minecraft Java Edition 1.21.1 の標準機能で使えます。

1. 「設定」→「リソースパック」からパックフォルダーを開きます。
2. `vesper-particles-1.21.1-0.4.0.zip` を入れ、一覧で有効にして「完了」を押します。

雨が地面で跳ねる様子や、鍾乳石から落ちるしずくを見てみてください。水中では泡や浮遊物の一部を透明にして、視界を遮る粒を減らしています。粒子の生成数や動きは変わりません。

### Vesper Pacing の導入（任意）

Java 21 以上で、使用中のローダーに合う JAR を **1つだけ** `mods` に入れます。

- [NeoForge 版](https://github.com/xpotato-mc/vesper-shaders/releases/download/pacing-v0.1.0/Vesper-Pacing-0.1.0-neoforge-1.21.1.jar)　NeoForge 21.1.268 で Iris と Sodium を併用して確認しました。
- [Fabric 版](https://github.com/xpotato-mc/vesper-shaders/releases/download/pacing-v0.1.0/Vesper-Pacing-0.1.0-fabric-1.21.1.jar)　Fabric Loader 0.19.5 以上が必要です。Fabric での Iris 併用は未検証です。

ビデオ設定で垂直同期をオフにし、最大フレームレートを選ぶと、プレイ中の上限変更にも追従します。無制限または垂直同期オンの場合は Minecraft の標準制御に戻ります。

NeoForge では「Mods」、Fabric では [Mod Menu](https://modrinth.com/mod/modmenu) から「Vesper Pacing」の設定画面を開きます。

**144 FPS にする例**　垂直同期をオフにし、ゲーム側の上限を 150 FPS に設定します。Pacing で「自動調整」を選び、FPS 上限に 144 を入力して「完了」を押します。[設定と動作条件](pacing/README.md)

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

## 夜空と水面

以下の GIF は、Vesper 0.3.1 のシェーダーで雲を切って描画したものです。[天体ごとの観測時刻と方角](ROADMAP.md)

### 星雲と天の川

![南の空に広がる青と赤紫の星雲を左右に見渡す様子](docs/images/nebula.gif)

晴れた夜、開けた湖で `/time set 114000` を試してみてください。南の空には星雲が、東の空には天の川の明るい部分が見えます。水面反射をオンにすると、星雲や天の川の淡い色が湖面にも映ります。水平線から上下約 37° の位置を見比べてみてください。

### 大彗星

![5夜にわたって位置を変える大彗星。細い青い尾と扇状の金色の尾が伸びる](docs/images/comet.gif)

同じ方角を5夜連続で、毎晩同じ時刻に見た様子です。3夜目の `/time set 474000` には、西から少し北寄りの空を約 38° 見上げると、青い尾と金色の尾を見比べられます。

### オーロラ

![星空に広がる青緑と紫のオーロラ](docs/images/aurora.gif)

強いオーロラを観察するには、`/time set 618000` で北の空を見上げてください。光の帯の揺らぎが分かるように、映像では時間を通常の6倍で進めています。

### 大流星雨

![北の空の一点から、白や金色の流星が放射状に走る様子](docs/images/storm.gif)

`/time set 906000` で北の空を約 62° 見上げると、流星が次々と四方に広がります。映像は等速です。流星群をオンにし、時間を進めたまま観察してください。

### 火球の分裂

![金色の火球が枝分かれし、破片の光が少しずつ消える様子](docs/images/fire.gif)

分裂の瞬間を拡大し、半分の速度で再生しています。北の空を約 35° 見上げて `/time set 329940` を実行すると、約3秒後に火球が現れます。分裂した直後を静止して見るには、時刻の進行を止めて `/time set 330016` を実行してください。

## 日食と月食

![左は月が太陽を覆い、再び光が戻る日食。右は月が影を通り、赤銅色から白に戻る月食](docs/images/eclipses.gif)

**左が日食、右が月食です。** 日食では太陽が細い弧になり、周囲の空も暗くなります。月食では月の輪郭が残り、影に入ったところから赤銅色に変わります。

日食と月食も同じシェーダーで雲を切って描画しました。太陽と月をそれぞれ追尾し、食の進み方を比べやすいように倍率と時間の進め方を左右で変えています。

### ゲーム内の天窓から見た様子

| 日食 | 月食 |
|---|---|
| ![天窓の奥で細い弧を残す太陽](docs/images/solar.jpg) | ![同じ天窓の奥に浮かぶ赤銅色の月](docs/images/lunar.jpg) |

コマンドが使えるワールドでは、日食は `/time set 102000`、月食は `/time set 978000` で観察できます。晴天にして、望遠鏡で真上を見てください。[観測の詳しい手順](docs/sky.md#動作確認)

## 光と水の見え方

![色ガラスの窓から斜めに差し込む光と、床に伸びる赤や橙の光](docs/images/glass.jpg)

色ガラスを通った日差しが床を染めます。太陽が動くと明るい場所も移ります。洞窟では、天井の隙間から差す光の強さを「光と影」から調整できます。

![桜の枝の下から見上げた朱色の鳥居と、柱を映す水面](docs/images/red.jpg)

水面を浅い角度で見ると映り込みが強まり、上からのぞくと水底が透けて見えます。洞窟では、黒曜石の上を流れる浅い水にも青みと波の筋が見えます。夜は雲の厚さに応じて、水面に映る月や星も暗くなります。

ゲーム内のスクリーンショットは専用ワールドで撮影しました。撮影時は 1920×1080、最高画質、洞窟の光の筋の強さ 1.25。日食は画角 4.5°、月食は 14° に撮影用カメラで拡大しました。掲載用に一部を縮小し、JPEG に変換しています。

## 画質を選ぶ

| プリセット | 主な違い |
|---|---|
| 軽量 | 光の筋や水底の集光模様を省き、影の距離を 64 ブロックに抑えます。 |
| 標準 | 光の筋、接地部分の陰影、明るい部分のにじみが加わります。 |
| 高画質 | 水面に画面内の建物や木が映ります。設置光源の遮蔽も有効になります。 |
| 最高画質 | 画面内の色から間接光を推定し、影の距離を 160 ブロックに広げます。 |

画面外の建物は水面に映らないことがあります。設置光源の遮蔽は試験機能で、光源が密集した建物や部分ブロックでは光が漏れる場合があります。ワールドの光量やモブの出現条件は変わりません。

## 開発と検証

[ZIPの命名規則と検査手順](PACK-NAMING.md) · [PacingのJAR規約](JAR-NAMING.md)

次回配布からZIP名は `vesper-shaders-{Minecraft版}-{配布版}.zip` と `vesper-particles-{Minecraft版}-{配布版}.zip` になります。上記の公開済みファイルは旧名のまま使えます。

JDK 21 で `./gradlew clean check lightProbe vesper vesperParticles` を実行します。Windows では `gradlew.bat` を使います。配布用 ZIP と診断用の [LightProbe](shaderpacks/LightProbe/README.md) が `build/distributions` に生成されます。

- [フレーム時間の計測と最適化方針](docs/performance.md)
- [照明・色調・天体の設計](docs/lighting.md)
- [瞬間光源の設計](docs/transient-light.md)（Java の比較試験用。配布パックには含まれません）

## ブランド素材

[アイコン・ロゴ・バナーのSVG原本と書き出し画像](docs/brand/README.md)を用意しています。

## 利用条件

[All Rights Reserved](LICENSE)。個人での利用と私的な改変が可能です。未改変の公式 ZIP は元のファイル名と告知を保ち、クレジットに [Vesper by Xpotato1024](https://github.com/xpotato-mc/vesper-shaders) を明記するなど、ライセンスの条件に従って MOD パックに同梱できます。単体での再配布やミラーは許可していません。
