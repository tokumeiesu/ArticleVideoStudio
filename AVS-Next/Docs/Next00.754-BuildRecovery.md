<!-- SPDX-License-Identifier: GPL-3.0-only -->
# AVS Next 00.754: ビルド停止の修正と事前点検

00.753からの正規差分です。Managerの「ZIP更新（自動判別）」へ入れます。ソースと成果物は別で、この版を適用しただけではインストーラー、署名、ストア配布の成立は示しません。

## 00.753で確認された停止点

直近のWindows診断ログ（Manager 4.07 / Next 00.753）では、前回修正した2件の10分タイムアウトは解消し、Rustに続いてFlutterで静的解析警告50件とテスト40件の失敗が残っていました。ビルド処理はSetup.exe作成前に停止しています。

## ファイルへの変更

- Flutterの静的解析警告を修正しました。エラー・警告を不問にする設定は追加していません。非推奨APIの情報診断は別です。
- 通常のDAWのエフェクトなしレーンをレイテンシー補正経路に混在できるようにし、音素調整のJSON型と、音源確認で非同期エラーを捕捉する処理を直しました。
- ComfyUIのソースキャッシュと履歴をWindows／POSIXのパス表記差で誤拒否しないようにし、既存のリンク・サイズ・更新時刻・ハッシュ検査は維持しました。公式画面との切り替えでワークフローのCanvas状態を保持します。
- PhotoCraftの生成シェーダーは透明ピクセル用の早期returnをif/elseへ置き換えました。型とuniformの順番は変えていません。ラスター回帰ではMaterialの定義色と純RGBを混同せず実ピクセルを検査します。
- NijiのDepthBoneのキー照合、アニメ選択を区別するGPU入力キー、モデル切替時の選択解除を修正しました。GPU実機描画の検証とは区別します。
- 古いテストのGUI表示名・フィクスチャを現行コードの契約と照合しました。テストの除外やビルドゲートの解除は行いません。

## 重い工程を始める前に検出すること

通常のビルドに先立ち、5OS分のアダプターとリリースのABIを照合し、対象OSの点検を進めます。実行ごとの `build-preflight.json` に検出内容を記録します。不足があっても修復可能な設定と、ビルド経路が成立しない原因を区別します。

| 対象 | 主な点検 |
| --- | --- |
| Windows | Flutterプラグインに必要なディレクトリリンク、Visual Studio用SDKの案内 |
| Linux / WSL | clang、CMake、Ninja、GTK／WebKitGTKの検出、LinuxネイティブとManagerのWSL経路の区別 |
| Android | 選択済みSDK・NDKの状態、JAVA_HOME/PATHでのJava確認（Flutter側の別設定と区別） |
| macOS | macOS SDKとXcodeの検出。WindowsからのWSL＋xtool経路はネイティブ証明にしない |
| iOS | iPhoneOS SDKとXcodeを別途確認。署名・プロビジョニング・配布は別判定 |

参考：[Flutter Windowsセットアップ](https://docs.flutter.dev/platform-integration/windows/setup)、[Flutter Linuxセットアップ](https://docs.flutter.dev/platform-integration/linux/setup)、[AndroidのJDK選択](https://developer.android.com/build/jdks)、[Flutter対応プラットフォーム](https://docs.flutter.dev/platform-integration)。

