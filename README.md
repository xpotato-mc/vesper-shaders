# Vesper（宵）

[![Release](https://img.shields.io/github/v/release/xpotato-mc/vesper-shaders)](https://github.com/xpotato-mc/vesper-shaders/releases/latest) [![Vesper](https://github.com/xpotato-mc/vesper-shaders/actions/workflows/build.yml/badge.svg?branch=main)](https://github.com/xpotato-mc/vesper-shaders/actions/workflows/build.yml) [![Iris](https://img.shields.io/badge/Iris-Minecraft_Java_1.21.1-44547a)](https://irisshaders.dev/) [![License](https://img.shields.io/badge/License-All_Rights_Reserved-555)](LICENSE)

![夕焼けの残る港。桟橋のランタンの先に、窓明かりがともる街が見える](docs/images/pier.jpg)

Vesper は Minecraft Java Edition 1.21.1 のオーバーワールド向けに作った Iris シェーダーです。夕暮れの雲が水面に映り、日が落ちると建物の窓や桟橋の灯りが浮かび上がります。

**[シェーダーをダウンロード](https://github.com/xpotato-mc/vesper-shaders/releases/download/v0.1.0/Vesper-Shaders-v0.1.0-mc1.21.1.zip)** · [リリースノート](https://github.com/xpotato-mc/vesper-shaders/releases/tag/v0.1.0) · [画質設定と天体観測](docs/sky.md)

## 導入方法

1. Minecraft 1.21.1 用の [Iris](https://irisshaders.dev/) と対応する Sodium を導入し、一度ゲームを起動します。Principia の MOD は不要です。
2. ビデオ設定から Iris のシェーダーパック画面を開き、パックフォルダーを開きます。`Vesper-Shaders-v0.1.0-mc1.21.1.zip` を展開せずに `shaderpacks` に入れます。
3. 一覧から Vesper を選んで適用します。最初は「標準」で、水辺から空を見上げてみてください。雲と水面の波が動き、夕方になると両方が橙色に染まります。

水しぶきや泡の見た目も変えたい場合は、[Vesper-Particles](https://github.com/xpotato-mc/vesper-shaders/releases/download/v0.1.0/Vesper-Particles-v0.1.0-mc1.21.1.zip) を ZIP のまま `resourcepacks` に入れ、リソースパック設定で有効にします。単独でも使えます。

## 光と水の見え方

![色ガラスの窓から斜めに差し込む光と、床に伸びる赤や橙の光](docs/images/glass.jpg)

色ガラスを通った日差しが床を染めます。太陽が動くと明るい場所も移ります。洞窟では、天井の隙間から差す光の強さを「光と影」から調整できます。

![桜の枝の下から見上げた朱色の鳥居と、柱を映す水面](docs/images/red.jpg)

水面を浅い角度で見ると映り込みが強まり、上からのぞくと水底が透けて見えます。夜は雲の厚さに応じて、水面に映る月や星も暗くなります。

3 枚とも撮影用に建築したワールドで撮影しました。1920×1080、最高画質、洞窟の光の筋の強さ 1.25。画像は掲載用に JPEG に変換しています。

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

## 利用条件

[All Rights Reserved](LICENSE)。個人での利用と私的な改変が可能です。未改変の公式 ZIP は元のファイル名と告知を保ち、クレジットに [Vesper by Xpotato1024](https://github.com/xpotato-mc/vesper-shaders) を明記するなど、ライセンスの条件に従って MOD パックに同梱できます。単体での再配布やミラーは許可していません。
