Minecraft Java Edition 1.21.1 用のクライアントMODです。フレームの表示間隔を整える自動調整が標準で有効になりました。120 FPS以外の上限とFabricにも対応しました。

## 導入

旧版のJARを外し、下のファイルからローダーに合う **1個だけ** を `mods` に入れてください。Java 21以上が必要です。シェーダーは任意です。

- NeoForge 21.1.268 で確認　`Vesper-Pacing-0.1.0-alpha.3-neoforge-1.21.1.jar`
- Fabric Loader 0.19.5 以上　`Vesper-Pacing-0.1.0-alpha.3-fabric-1.21.1.jar`（Fabric API不要）

以前の起動引数 `-Dvesper.pacing.adaptive=true` と `-Dvesper.pacing.disabled=true` は参照しません。以前無効にしていた方は、引き続き無効にする場合、下記の `mode=off` を設定してください。

## FPSの選び方

垂直同期をオフにし、ゲームのビデオ設定で最大フレームレートを選びます。プレイ中に上限を変えると、待ち時間を計算し直します。無制限・垂直同期オン・メニュー表示中・ウィンドウが非アクティブのときはMinecraftの標準制御に戻ります。

144 FPSなど、スライダーで選べない上限は初回起動後に `config/vesper-pacing.properties` を編集し、ゲームを再起動してください。例えばゲーム側を150に設定し、次のように記入します。

```properties
mode=adaptive
maxFps=144
```

- `maxFps=0` はゲームに追従します。10～259の整数を指定すると、ゲーム側の有限の上限と小さい方を使います。165 FPSならゲーム側を170、ファイルを165に設定します。
- `mode=adaptive` は描画に余裕があるとき、待ち時間の一部を次の描画の前に移します。`fixed` は画面交換前だけ待ち、`off` は標準制御を使います。

## 確認範囲

NeoForgeではIris 1.8.12、Sodium 0.6.13、Vesper Shaders 0.1.1-alpha.7を併用して165 FPS指定を確認しました。Fabricではシェーダーなしで144 FPS指定を確認しました。両方で60、90、120、無制限への切り替えも試しています。FabricでのIris併用と長時間の安定性は未検証です。描画負荷が高いときは指定したFPSに届かない場合があります。

## ビルド

PowerShell 7、JDK 23（Java 21向けにコンパイル）、Minecraft 1.21.1、NeoForge 21.1.268、Fabric Loader 0.19.5 のローカルライブラリを使用します。Fabricの起動時に生成される同バージョンの client-intermediary.jar を指定します。依存ライブラリの場所とバージョンは build.ps1 に記載しています。

```powershell
./build.ps1 -GameHome "$env:APPDATA/.minecraft" -FabricClient "C:/path/to/client-intermediary.jar"
```

出力先は dist です。Minecraft本体やマッピング済みクライアントは配布物に含まれません。
