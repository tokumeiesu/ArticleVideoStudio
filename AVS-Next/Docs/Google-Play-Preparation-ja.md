<!-- SPDX-License-Identifier: GPL-3.0-only -->
# AVS Next: Google Play 配布準備

対象: Android スマートフォン・タブレット。2026-12-16時点の公式要件。
この手順は公開・申請やアプリ設定を変更しません。

## アプリ識別と署名

- 公開 Preview 4 は `org.articlevideo.studio`、versionCode 10282。現行 Next 00.750 の Flutter Android 雛形（固定環境 Flutter 3.50.3）では `org.articlevideo.next.avs_next`、versionCode 200、releaseもデバッグ署名です。初回は **Nextを別アプリ** として準備し、確定前にPlay ConsoleでアプリIDを確認。旧版はアンインストールせず、両方を入れた状態でプロジェクトの書き出し・読み込みを検証します。ビルドの実版番号は完全版AABを検査して確定します。
- Manager 4.04のAndroid通常ビルドはAPK候補で、Google Play用署名済みAABではありません。リリース用Gradle構成でローカルのアップロード鍵を指定し、正式なAVSのFlutter/Rustステージ済みプロジェクトから `flutter build appbundle --release` を生成する経路が必要です。ステージしない空のFlutter雛形のAABは提出しません。
- [Play App Signing / 署名](https://developer.android.com/studio/publish/app-signing?hl=ja)を利用し、アップロード鍵と配信用のアプリ署名鍵を区別。秘密鍵、パスワード、`key.properties` はソースZIPやログ、GitHub、チャットに入れません。以下の検査に必要なのは**公開証明書のSHA-256**のみです（Play Consoleに表示される「アップロード鍵の証明書」、初回はローカルのアップロード証明書と照合）。

## AAB技術ゲート

新規/更新は[API 36以上](https://support.google.com/googleplay/android-developer/answer/11926878?hl=ja)、[16 KBページ対応](https://developer.android.com/guide/practices/page-sizes?hl=ja)も必要。現行Flutter SDK既定はcompile/target API 36、NDK 28.2.13676358、生成されたGradleのAGP 9.3.1ですが、SDKの値だけではRustや第三者.soの実対応を保証しません。

公式の[bundletool-all 1.18.3 JAR](https://github.com/google/bundletool/releases/tag/1.18.3)とJDKを用意し、取得元を確認してから、以下をローカルで実行します（実ファイル名に置換）:

```powershell
python Tools/android_play_preflight.py .\app-release.aab --bundletool .\bundletool-all-1.18.3.jar --upload-cert-sha256 "<アップロード証明書 SHA-256>"
```

- JARは公式アセット SHA-256 `a099cfa1543f55593bc2ed16a70a7c67fe54b1747bb7301f37fdfd6d91028e29` に固定し、異なるファイルは実行しません。
- PATHにJDKの3ツールがなければ `--jdk-bin` にJDKのbinディレクトリを指定。IDを変更した場合は `--application-id`、既にNextをPlayで配布済みの場合は最高 versionCode を `--previous-play-version-code` で指定。旧Previewの10282は対象が別アプリなので比較しません。
- PASSはAABの構造、アプリID・対象API・versionCode、64-bit native ABI、16KB用AAB設定とELF、アップロード署名の確認のみ。公開可否を意味しません。テスト用に生成したAPKも `zipalign -c -P 16 -v 4` で検査し、16KB実機/エミュレーターで起動・編集・書き出しを確認し、Play内の実配信APKも確認します。
- [新規アプリのテスト要件](https://support.google.com/googleplay/android-developer/answer/14151465?hl=ja)：2023-11-13より後に作成された個人アカウントは、内部試験から進めても、本番アクセス申請前に最低12人のテスターが連続14日以上参加するクローズドテストが必要です。該当性はアカウントで確定。アカウント種別/地域で表示される登録・本人確認もPlay Consoleを正とします。

## データ・機能・権利: 未申告のまま提出しない

- [データ セーフティ](https://support.google.com/googleplay/android-developer/answer/10787469?hl=ja)と[プライバシーポリシー](https://support.google.com/googleplay/android-developer/answer/10144311?hl=ja)を、実AABから作成。URL記事取得、アプリ内WebView/検索、任意クラウド接続、音声/画像/動画の入力と保存/送信、SDK/障害ログ、モデル取得は「機能・データ・送信先・送信条件・保持」を別々に実測。オンデバイスだけで処理するものと端末から送信するものを区別。「一切収集しない」とは未確認のまま記載しません。アプリ内とストアから公開ポリシーにアクセスできるようにします。
- [AI生成コンテンツ](https://support.google.com/googleplay/android-developer/answer/13985936?hl=ja)：Play版に含む生成機能の適用範囲を確認し、対象の機能では制限対象コンテンツの防止とアプリ内で報告できる経路を用意。未実装の機能は提出版で有効にしません。
- [端末とネットワークの不正使用に関するポリシー](https://support.google.com/googleplay/android-developer/answer/16559646?hl=ja)：モデル重み・素材など実行しないデータの取得と、実行ファイル `.so/.dex/.jar` やネイティブ依存を含むカスタムノード・wheelの配信を区別。Play版から外部実行コードの取得・APK自己更新を切り離します。インタープリターがあれば一律に許されるとはみなしません。
- 同梱ライブラリ、モデル、フォントはNext本体のGPL-3.0-onlyに一括変更しません。実AABの台帳で再配布可否と必要な表示を照合し、権利未確認素材は外します。配布バイナリと対応ソースの組み合わせ、Play配布条件との整合も確認してから提出します。
- [審査準備](https://support.google.com/googleplay/android-developer/answer/9859455?hl=ja)：アプリのアクセス方法、広告、年齢区分・対象ユーザー、実際に要求する権限、情報開示を記録。画面キャプチャを有効にするならMediaProjection同意、フォアグラウンドサービスの宣言と審査情報も実AABで確認。ストア画像と説明には実装・検証済みの機能だけを掲載します。
