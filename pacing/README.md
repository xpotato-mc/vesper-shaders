# Vesper Pacing 0.1.0-alpha.4（開発版）

Minecraft Java Edition 1.21.1 でフレームの表示間隔を調整するクライアント MOD です。Java 21 を使用し、ローダーに合う JAR を1つだけ `mods` に入れます。

## 設定画面

- NeoForge では「Mods」から「Vesper Pacing」を選び、設定画面を開きます。
- Fabric では [Mod Menu](https://modrinth.com/mod/modmenu) の MOD 一覧から「Vesper Pacing」を選び、設定ボタンを押します。Mod Menu は設定画面を開く場合に使います。

ビデオ設定で垂直同期をオフにし、最大フレームレートを有限の値にします。たとえば 144 FPS に抑えるには、ゲーム側で 150 FPS、Pacing の「FPS 上限」で 144 を指定します。

「完了」で保存し、プレイに戻ると反映されます。「キャンセル」または Esc で変更を破棄します。

| 設定 | 動作 |
|---|---|
| 自動調整 | 描画に余裕があるときは待ち時間の一部を次の描画の前に移します。 |
| 固定 | 画面を切り替える直前だけ待ちます。 |
| オフ | Minecraft の標準制御を使います。 |
| FPS 上限 0 | ゲーム側の上限に追従します。 |
| FPS 上限 10～259 | ゲーム側と Pacing の上限のうち低い方を使います。 |

垂直同期がオンのとき、上限が無制限のとき、メニュー表示中、ウィンドウが非アクティブなときは Minecraft の標準制御を使います。

ファイルで設定する場合は、ゲームを終了してから `config/vesper-pacing.properties` の `mode`（`adaptive`、`fixed`、`off`）と `maxFps` を編集します。

## ビルドと検証

JDK 21 と PowerShell 7 を使います。NeoForge 21.1.268 と Fabric Loader 0.19.5 のライブラリを含むゲームディレクトリ、1.21.1 の intermediary 形式のクライアント JAR、Mod Menu 11.0.3 の JAR を指定します。

```powershell
./build.ps1 -GameHome $gameDir -FabricClient $clientJar -ModMenu $modMenuJar
```

両ローダーのコンパイルと JAR の内容を確認しました。設定の保存・読込と入力範囲は SettingsTest.java で検証済みです。ゲーム内での画面表示、操作、保存後の FPS の変化は未確認です。
