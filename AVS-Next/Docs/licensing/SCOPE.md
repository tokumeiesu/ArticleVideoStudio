<!-- SPDX-License-Identifier: GPL-3.0-only -->
# AVS Nextのライセンス適用範囲 / Licensing scope

AVS Nextの権利を確認できた独自ソースには **GNU General Public License, Version 3 only (SPDX: GPL-3.0-only)** を採用します。第3版以降を自動的に許諾するものではありません。原文は [GPL-3.0-only.txt](GPL-3.0-only.txt) にあります。このポリシーは、管理用ソースツリー全体・公開GitHub文書ツリー全体への一括許諾ではありません。

00.750でゼロから作成し、第三者ソースを転載していない次の4ファイルと、下記00.751の独自ファイルを明示対象とします。追加対象はファイル単位で、出所・権利者・版・ハッシュを確認して記録し、該当ファイルのSPDX表示を整備してください。

- `Docs/licensing/SCOPE.md`（この文書）
- `Docs/licensing/CORRESPONDING-SOURCE.md`
- `Tools/license_release_gate.py`
- `Tests/test_license_release_gate.py`

00.751の追加対象（独自のストア配布手順と検査のみ）:

- `Docs/Google-Play-Preparation-ja.md`
- `Docs/Store/README.md`
- `Docs/Store/iOS-App-Store-Preparation-ja.md`
- `Docs/Store/iOS-review-template.json`
- `Tests/test_android_play_preflight.py`
- `Tests/test_ios_store_preflight.py`
- `Tools/android_play_preflight.py`
- `Tools/ios_store_preflight.py`

00.752で明示対象に加える独自配布支援: `Tools/distribution_package.py`, `Tests/test_distribution_package.py`, `Adapters/Android/android_toolchain.py`, `Tests/test_android_build_artifact.py`, `Docs/Store/Build-Packages-ja.md`。既存・移植ファイルは引き続き個別審査です。

00.753で明示対象に加える独自ビルド支援: `Tools/build_speed.py`, `Tests/test_build_speed.py`, `Docs/Next00.753-BuildSpeed.md`。既存ファイルの適用範囲は変更しません。

00.754で明示対象に加える独自点検資料: `Tools/build_preflight.py`、`Tests/test_build_preflight.py`、`Docs/Next00.754-BuildRecovery.md`。既存ファイルの適用範囲は変更しません。

従来のFlutter/Rust実装・OSアダプターは採用方針の対象候補です。このツリーの存在や名称、明示ヘッダー不在だけでは既存ファイルの権利帰属・移植範囲を立証しません。この版では既存ソースのヘッダーを上書きしません。ファイルを公開するには、記録された由来と、対象の著作権者または適法な許諾の根拠を先に確認します。

第三者の原文・著作権表示・NOTICEは維持します。Niji系/Inochi2D、PhotoCraft、Flutter/Dart、Cargoやネイティブ依存、フォント・モデル・音声素材・ロゴ・テンプレートは一括でGPLに変更しません。各OSで実際に同梱・リンクするものに合致した条件を確かめてください。複合物についてGPLとの両立を確認できない場合は公開用成果物に含めません。配布ライセンス本文自体はFSFの原文をセクション冒頭の許可に基づいて掲載するものであり、AVSが作成した文書ではありません。

Universal Managerは別枠です。Apache-2.0は独立性と権利の確認後の候補で、採択していません。Foundation、過去のプレビュー成果物、GitHubの文書だけの枝にも遡って適用しません。iOS/iPadOSのApp Store向け配布は条件と署名・実機を確認するまで保留です。

GPL-3.0-only applies to explicitly verified AVS Next originals, not the entire managed tree or documentation repository. Existing third-party terms and notices remain intact. Universal Manager, Foundation, earlier binaries and unverified assets are not relicensed. Apple's store distribution is on hold. See [the release procedure](CORRESPONDING-SOURCE.md).
