# Vesper 配布用ZIPの命名規則

0.3.5から、正式版・開発版とも以下の形式を使います。公開済みのZIPは旧名とURLを維持します。診断用の LightProbe.zip は対象外です。[Pacing のJAR規約](JAR-NAMING.md)も参照してください。

| 種類 | ファイル名の例 | 導入先 |
|---|---|---|
| シェーダー | `vesper-shaders-1.21.1-0.3.5.zip` | `shaderpacks` |
| パーティクル | `vesper-particles-1.21.1-0.3.5.zip` | `resourcepacks` |

- `vesper-{shaders|particles}-{Minecraft版}-{配布版}.zip` の順に小文字で記載します。ローダー名、版の前の v と mc は省きます。
- `gradle.properties` の minecraftVersion と vesperVersion を両パックで共有します。現在の対象は 1.21.1 です。タグは `v{配布版}` です。
- 配布版は X.Y.Z または X.Y.Z-dev.N、X.Y.Z-alpha.N、X.Y.Z-beta.N、X.Y.Z-rc.N。N は正の整数で、余分な先頭ゼロは使いません。
- 公開時は単独配布も可能です。同じ種類の重複、異なる版の混在、別のZIPの混入はエラーになります。

## 公開前の検査

JDK 21 と Python 3.11 以上でリポジトリ直下から実行します。Windows の場合は gradlew.bat を使います。

```bash
./gradlew clean vesper vesperParticles
python3 tests/distributions.py
```

両パックを検査した後、配布対象だけを空の staging に集め、実際のタグで照合します。両方を配布する場合は `--both` を指定します。

```bash
python3 tools/check_packs.py --tag v0.3.5 --both staging/*.zip
```

GitHub Actions の Vesper でビルドした両方のZIPを検査します。Release ZIPs は公開後に添付ZIPとタグ時点のソースを比較します。ファイル一覧、各ファイルの内容、LICENSE、Particles の pack_format を確認します。公開を自動で取り消す機能はありません。公開イベントが発生しなかった場合は Actions からタグを指定して再検査できます。
