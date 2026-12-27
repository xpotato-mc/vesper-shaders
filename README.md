# Vesper（宵）

Minecraft Java Edition 1.21.1 向けの独立したシェーダープロジェクト。窓のある部屋と暗い外壁の明暗差、星を観察できる夜空、短時間の発光を扱う。Principia の MOD は不要。

## 導入方法

[GitHub Releases](https://github.com/xpotato-mc/vesper-shaders/releases) から Minecraft のバージョンに合う ZIP を選び、展開せずに配置します。

| 配布ファイル | 配置先 | 有効化 |
|---|---|---|
| Vesper-Shaders-v0.1.0-alpha.7-mc1.21.1.zip | shaderpacks | Iris のシェーダー設定 |
| Vesper-Particles-v0.1.0-alpha.7-mc1.21.1.zip | resourcepacks | リソースパック設定（任意） |

標準画質から試してください。高画質では水面に画面内の建物や木が映り、最高画質では間接光も加わります。水しぶきや泡のテクスチャは単独でも使えます。[画質設定と天体観測](docs/sky.md) に設定項目と制限をまとめています。Iris 実機での見た目や速度は未検証です。

[LightProbe](shaderpacks/LightProbe/README.md) は地形のブロック光と天空光を比較する開発用パックです。

## 利用条件

[All Rights Reserved](LICENSE) 。個人での利用と私的な改変が可能です。未改変の公式 ZIP はファイル名と告知を維持し、Vesper by Xpotato1024 と[公式ページ](https://github.com/xpotato-mc/vesper-shaders)を明記するなどの条件で MOD パックに同梱できます。単体での再配布やミラーは許可していません。

## 開発

- JDK 21 で `./gradlew clean check lightProbe vesper vesperParticles` を実行すると、動的光源の Java 試験を実行し、build/distributions に LightProbe.zip とリリース番号・対応バージョン付きの両 ZIP を生成する。Windows は gradlew.bat を使う。
- [照明・色調・天体の設計](docs/lighting.md) と [瞬間光源・魔法陣・曳光弾の設計](docs/transient-light.md) を参照。lighting の Java コードは比較試験用で、ゲーム内で動作する MOD ではない。
- [Principia Core の遮光試験](https://github.com/xpotato-mc/principia-core/blob/main/neoforge/src/gameTest/java/dev/xpotato/mc/neoforge/LightingGameTests.java) はサーバーの光量を測る。画面の検証はこのリポジトリで行う。
