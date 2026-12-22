<!-- SPDX-License-Identifier: GPL-3.0-only -->
# AVS Next: iOS / iPadOS App Store と TestFlight

2026-12-16時点。**配布候補をローカルで点検する手順**です。Appleの承認、暗号学的な署名検証、アップロード、審査提出、公開を行う手順ではありません。

## 1. 現在できること、まだできないこと

Universal ManagerのWindows＋WSL＋xtool経路は開発・リンク確認に残します。現行工程の `AVS.app.partial` は未署名です。Mac側の従来Next経路も `flutter build ios --release --no-codesign` と後工程による `.app` で、どちらもApp Store用IPAではありません。署名だけ付け直せば提出できるとは判断しません。

2026年12月現在、Appleの公開最低条件はXcode 26以降とiOS 26 SDK以降。手持ちのXcode 27.1は**版番号上は満たします**が、使った実際のXcode/SDKとリンク結果、署名、App Store Connectの検証が別途必要です。2027年4月からiOS/iPadOS 27 SDK以降が告知されており、この検査ツールでは保守的に2027-04-01からiOS SDK 27とiOS 15以上を要求します。提出直前に[AppleのSDK要件](https://developer.apple.com/app-store/submitting/)と[サポート一覧](https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds/)を確認します。

## 2. 提出物を組み立てる前の条件

1. **ライセンスを先に確認**: [GPLv3 §§6・10・12](https://gcc.gnu.org/onlinedocs/libstdc%2B%2B/manual/appendix_gpl.html)と[Apple配布契約・最小EULA条件](https://developer.apple.com/support/terms/apple-developer-program-license-agreement/)を、実際に送るビルドについて照合。配布経路の追加条件、必要な場合のインストール情報、対応ソース、第三者コード・モデル・フォント・音源の権利を文書化します。カスタムEULAだけで解決済みとみなさず、権限のない第三者著作物を再許諾しません。新たなライセンス例外や二重ライセンスを採る場合は全ての必要権利者の確認と別決定が必要です。確認できるまでTestFlightへのアップロードも保留です。この更新はNextのGPL-3.0-only方針やiOS公開保留を変更しません。
2. **ストア用ビルドで機能を分ける**: Appleの[2.5.2・2.5.6・5.2](https://developer.apple.com/app-store/review/guidelines/)を確認。ComfyUI上流コード取得、Python/wheels、外部のカスタムノード、更新後に動くネイティブコード、権利未確認の音声・モデルは提出版の実行経路と同梱物から切り離します。モデル等の実行されないデータの取得は別に審査します。現行アプリの開発経路ではこれを完了していません。この最初の提出向け検査はアプリに入ったPythonスクリプトや未展開コードアーカイブも保守的に保留します。ビルド時シェーダー・素材登録・旧版の機能を隠すのではなく、提出用のビルド構成と審査メモで実際の挙動を明示します。内蔵WebはWKWebView等の許可された経路とし、第三者音声・動画の取り込み・変換に必要な権利を確認します。
3. **データとプライバシーを実測**: 記事URL取得とWeb検索/閲覧、プロジェクトやメディア、マイク、カメラと顔/手のランドマーク、画面録画/音声、生成・クラッシュログ、任意外部AIとモデル取得について、送信条件・宛先・保持・削除をリリース候補で確認。第三者AIへの個人データ共有を入れるなら事前に明示し個別に許可を得ます。Platform/App Privacyの表示は実測に基づき、ウェブ公開のプライバシーとサポートURLを用意し、アプリ内にもプライバシーへの導線を置きます。Flutterやpath_provider等の解決済みSDKを、該当する[SDKのプライバシー文書・署名要件](https://developer.apple.com/support/third-party-SDK-requirements/)と[Required Reason API](https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api)に照合します。該当時にカメラ・マイク・写真の目的、追跡、アカウント削除も確認。空のPrivacyInfoや「収集なし」の推測で代用しません。[App Privacy Details](https://developer.apple.com/app-store/app-privacy-details/)
4. **アプリ識別と正式なアーカイブ**: Apple Developer Programのチーム、変更しない明示的Bundle ID、App Store Connectのアプリレコードを本人が確定。現行生成の開発用ID `org.articlevideo.next.avs_next` は登録用ではありません。iOS初回版の候補はマーケティング 1.0.0 と増加するCFBundleVersionを別管理。アイコン・Launch Screenを含む検証済みStoreソースからMacのXcodeでRelease archiveし、[Flutter公式のIPA手順](https://docs.flutter.dev/deployment/ios)でApp Store Distribution用に署名して書き出します。Rust/native/plugin/Xcodeの完全なStore候補は今回まだできていません。Apple Distribution証明書とApp Storeプロビジョニングの照合、ネストした署名、公開用のASR/App Review要件をMacのXcodeで検証します。証明書秘密鍵・APIキー・プロファイル原本をチャット、ソースZIPやGitHubに入れません。[Appleのプロファイル案内](https://developer.apple.com/help/account/provisioning-profiles/create-an-app-store-provisioning-profile/)
5. **試験から提出**: 条件を満たしたIPAだけを内部TestFlight→実機テスト（iPhone/iPad、取り込み/保存、書き出し、更新復旧、権限拒否）→必要に応じ外部TestFlight（初回ベータ審査）→App Reviewに進めます。配信地域、データ/年齢/第三者素材・暗号化の輸出コンプライアンス、App Reviewメモ・連絡先・スクリーンショット、公開方法を確定。暗号化が関係するときに `ITSAppUsesNonExemptEncryption=NO` を推測で指定しません。[暗号化の提出手順](https://developer.apple.com/help/app-store-connect/manage-app-information/overview-of-export-compliance/)・[TestFlight概要](https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview/)。

## 3. オフライン検査

Universal Manager 4.05では「詳細操作 → iOSストア候補IPAを検査…」。Python CLIではNextのフォルダーで以下を実行します。IPAがまだ無ければ、1行目で現行ソースに残る具体的な確認項目を記録できます。

```powershell
python -B Tools/ios_store_preflight.py --source .
python -B Tools/ios_store_preflight.py .\AVS.ipa --source .
python -B Tools/ios_store_preflight.py .\AVS.ipa --source . --record .\ios-review.json
```

前の出力を使い、`iOS-review-template.json` のIPAとNextのSHA、アプリID・版を現物から記録。公開URLと、各項目について担当者が確認した資料への参照を記録します。レビューした項目だけ `status: "reviewed"`。内部TestFlight、外部TestFlight、本番の区分を実態に合わせます。Team ID、プロファイル本文、証明書や秘密情報は検査出力しません。終了コード2/`HOLD`のまま送信しません。

形式、ハッシュ、プロファイル内容、ARM64デバイス向けMach-O、プライバシー宣言の構文を確認しますが、暗号学的なApple署名/CMSの信頼、宣言の正しさ、権利判断、App Store Connectのレコードや承認、端末挙動は検証しません。Apple提出済みIPAの再配布物や拡張入りIPAもこの初回プロファイルの対象外です。ローカル成功はAppleの承認ではありません。
