# 洞窟の浅瀬と水面の描画時間

天空光の弱い浅瀬では、水底の模様を波に合わせてずらし、水面の傾斜方向に沿って細かな波を動かす。水面より手前の物体は屈折に使わない。画面空間反射（SSR）を有効にすると、岩や溶岩などの画面内の色を近距離で反射する。水と同じ高さの溶岩や画面外の光源が常に映るわけではない。

洞窟の反射は最大7ステップで探索し、空の計算を省く。屋外では反射と水中からの屈折に必要な空の計算を共通化した。入水の境界で両方が寄与するときは二方向を重みに応じて合成してから空を一度評価する。

## 測定方法

Intel UHD Graphics 630、Windows OpenGL 4.6、ドライバー 31.0.101.2140。1280×720 の全画面に合成した水面を描き、rc.6 と rc.7 のフラグメントシェーダーを交互に実行した。標準の設定から SSR だけを切り替えた。10回のウォームアップ後、各61回の GL_TIME_ELAPSED を測定。数値は水面パス単独のミリ秒で、ゲーム全体のフレーム時間や実機の FPS には換算できない。特に画面内の水の割合、反射の命中率、GPU とドライバーによって差が出る。

## 再現手順

リポジトリのルートで次の Python コードを実行する。rc.6 のタグがローカルに必要。

```python
from pathlib import Path
from subprocess import check_output
import sys
sys.path.insert(0,'tools')
from check_sky import ROOT, expand
p=ROOT/'world0/gbuffers_water.fsh'
rel='shaderpacks/Vesper/shaders/world0/gbuffers_water.fsh'
Path('old.frag').write_text(expand(check_output(['git','show','v0.3.2-rc.6:'+rel],text=True)))
Path('new.frag').write_text(expand(p.read_text()))
Path('lattice.bin').write_bytes((ROOT/'lattice.bin').read_bytes())
```

同じディレクトリに JDK 21 と LWJGL 3.3.3（core、GLFW、OpenGL と対応する native JAR）を用意し、Windows で以下を実行する。

```powershell
javac -proc:none -cp '*' tools/WaterBench.java -d .
java -cp '.;*' WaterBench old.frag new.frag
```

水面は合成した平面で、深度と反射色も固定の試験データを使う。指定領域 256×128 の RGBA 各8ビットを読み戻して比較する。洞窟の実際の地形と入水時の画質は別途確認が必要。

## 実測値

| SSR | 場面 | rc.6 中央値 | rc.7 中央値 | rc.6 95パーセンタイル | rc.7 95パーセンタイル |
|---|---|---:|---:|---:|---:|
| オフ | 洞窟 | 13.2683 | 2.0988 | 14.6439 | 3.2405 |
| オフ | 昼 | 14.0095 | 6.1505 | 14.8497 | 6.2964 |
| オフ | 夜 | 34.9257 | 9.6840 | 35.1267 | 9.7999 |
| オン | 洞窟 | 17.1008 | 4.0304 | 19.0094 | 4.3011 |
| オン | 昼 | 19.4526 | 8.1953 | 20.7420 | 8.5024 |
| オン | 夜 | 31.0203 | 12.2966 | 32.1955 | 12.4999 |

昼と夜は比較領域の最終フレームで RGBA の差がゼロだった。別試験で流水に傾きを与え、暖色を含む壁を配置したところ、SSR をオンにすると 32,768 画素のうち 4,625 画素で赤成分が 3 階調以上増加した。これは反射が現れることの確認で、実際の溶岩の明るさの評価ではない。
