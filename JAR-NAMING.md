# xpotato-mc 配布用JARの命名規則

次回リリースから、正式版と開発版の両方に適用します。既存の配布URLを保つため、公開済みのファイル名は変更しません。シェーダーとリソースパックには[ZIPの命名規則](PACK-NAMING.md)を適用します。ソースZIPと開発用ライブラリは対象外です。

```text
{series}-{mod}-{loader}-{minecraft}-{version}.jar
principia-core-neoforge-1.21.1-0.1.12.jar
principia-insight-fabric-1.21.1-0.1.5-beta.1.jar
vesper-pacing-neoforge-1.21.1-0.1.0.jar
```

- 英字は小文字、項目の区切りはハイフン。シリーズ名は省略しません。上記は書式例です。
- ローダーは `fabric` または `neoforge`。現行の対象は Minecraft Java 1.21.1 です。
- MOD版は `X.Y.Z`。開発版では `-dev.N`、`-alpha.N`、`-beta.N`、`-rc.N` のいずれかを付けます。N は1以上、数値の先頭に余分なゼロを付けません。
- タグは Principia で `v{version}`、Vesper Pacing で `pacing-v{version}`。JAR名と内部の版には v を付けません。
- Core と Weather は NeoForge 各1本、Insight・Ambience・Pacing は Fabric と NeoForge 各1本を同じ版で配布します。

## 公開前の確認

Python 3.11 以上を使用します。今回配布するJARだけを空のディレクトリに集め、リポジトリのルートで次を実行します。タグとパスは対象に合わせて変更してください。

```bash
python3 tools/test_jar.py
python3 tools/check_jar.py --tag pacing-v0.1.0 staging/*.jar
```

PowerShell では `$files = (Get-ChildItem staging/*.jar).FullName` の後に `python tools/check_jar.py --tag pacing-v0.1.0 @files` を実行します。エラーが出た場合は公開前にビルド設定を修正してください。

検査はファイル名、内部のローダー別メタデータ、MOD ID、版、タグ、必要なJARの過不足を照合します。単体ビルドの検査にはタグを省いて `--loader fabric` または `--loader neoforge` を指定できます。

GitHub Actions の Release JARs は push と PR で検査コードをテストし、公開イベントで添付JARを再検査します。公開後の検査は公開を取り消しません。イベントが発火しない場合は Actions からタグを指定して手動実行できます。

Pacing のビルドには Python 3.11 以上の python コマンドも必要です。シェーダーのタグは自動検査の対象外です。
