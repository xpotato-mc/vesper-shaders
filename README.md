# Vesper（宵）

Minecraft Java Edition 1.21.1 向けの独立したシェーダープロジェクト。窓のある部屋と暗い外壁の明暗差、星を観察できる夜空、短時間の発光を扱う。Principia の MOD は不要。

## 現在使えるもの

[LightProbe](shaderpacks/LightProbe/README.md) は不透明な地形のブロック光と天空光を比較する診断用パック。Iris の shaderpacks に LightProbe.zip を置く。以前の Principia-LightProbe から更新する場合は旧パックを選択解除する。

[Vesper.zip](https://github.com/xpotato-mc/vesper-shaders/releases/download/v0.1.0-alpha.2/Vesper.zip) は通常世界向けの試作版。水深で変わる透明度、波に反射する空と太陽、草木の揺れ、日差しと影、雲、透ける雨と水たまりを描く。[画質設定と天体観測](docs/sky.md)を参照。Iris 実機での見た目や速度は未検証。

## 開発

- JDK 21 で `./gradlew clean check lightProbe vesper` を実行すると、動的光源の Java 試験を実行し、build/distributions に LightProbe.zip と Vesper.zip を生成する。Windows は gradlew.bat を使う。
- [照明・色調・天体の設計](docs/lighting.md) と [瞬間光源・魔法陣・曳光弾の設計](docs/transient-light.md) を参照。lighting の Java コードは比較試験用で、ゲーム内で動作する MOD ではない。
- [Principia Core の遮光試験](https://github.com/xpotato-mc/principia-core/blob/main/neoforge/src/gameTest/java/dev/xpotato/mc/neoforge/LightingGameTests.java) はサーバーの光量を測る。画面の検証はこのリポジトリで行う。
