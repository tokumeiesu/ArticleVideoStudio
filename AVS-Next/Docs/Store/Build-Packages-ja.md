<!-- SPDX-License-Identifier: GPL-3.0-only -->
# Next 00.752 / Universal Manager 4.06: 5形式の配布候補

Manager 4.06とNext 00.752を適用し、通常の「選択したOSをビルド」を使用します。前回と違う基底の更新ZIPを再適用しません。ビルドや署名が止まった場合は別の拡張子に変更して成功扱いにしません。ローカルで生成できた時だけ `Distribution` フォルダーに実ファイルとSHA-256を持つ `distribution.json` ができます。実行候補が生成済みでも配布形式がない場合は `NOT_GENERATED` と理由を記録します。

- **Windows Setup.exe**: 完成したFlutter/RustリリースフォルダーをNSISで梱包。ログに出たWindowsのリンク権限は、ユーザーがWindows設定で開発者モードを許可してから再試行。NSIS不足時の導入はユーザー承認が必要です。
- **Linux AppImage**: 選択WSLのLinux用Flutter・Rustと、アーキテクチャに一致するAppImageツール／Type-2ランタイムが必要です。Managerはx64の公式固定ファイルを同意後に隔離取得可能。生成候補のLinuxシステムライブラリ互換・実機動作は別途確認します。
- **macOS DMG**: 完成済みFlutter/Rust `.app` からmacOSのhdiutilで作成。WSLでも、信頼済みHFS+/UDIFツールとリンクのない完成済み `.app` があればラウンドトリップ照合する経路があります。現在のWSLの `.app.partial` は投入しません。署名や公証は本更新の外です。
- **Android APK**: Windows標準SDKまたはManager用SDKのAPI 36、NDK r28cとWindows用clang/JNIヘッダーを先に照合。正式のFlutter/Rustビルド出力をAPKとして検査・コピーします。Play Storeには別経路の署名済みAABが必要です。
- **iOS IPA**: 既に署名済みでプロビジョニングされた完全なiOS実機用 `.app` をmacOSで署名検証してIPAに格納。署名鍵用の処理はありません。実機ARM64とコンパイル済みのリソースが揃った未署名 `.app` だけは、明示指定で再署名必須の開発候補 `*-RESIGN-REQUIRED.ipa` にできます。WSLで部分出力やAOTだけの状態は対象外。App Store/TestFlight提出に流用しません。

## 既存の完成ビルドを明示して梱包するCLI

```sh
python -B Tools/distribution_package.py windows /path/avs_next.exe /path/new-dist --version 0.1.0-next.0.752
python -B Tools/distribution_package.py linux /path/avs_next /path/new-dist --version 0.1.0-next.0.752
python -B Tools/distribution_package.py macos /path/AVS.app /path/new-dist --version 0.1.0-next.0.752
python -B Tools/distribution_package.py android /path/app-release.apk /path/new-dist --version 0.1.0-next.0.752
python -B Tools/distribution_package.py ios /path/AVS.app /path/new-dist --version 0.1.0-next.0.752
```

既に署名済みiOSを提出する場合は、引き続き00.751のストア検査と権利・プライバシー・Appleの審査が必要です。API鍵、証明書秘密鍵はチャットやソースに添付しません。開発IPAを要求する場合に限りCLIへ `--unsigned-ios-development` を明示します。ストア用ではありません。
