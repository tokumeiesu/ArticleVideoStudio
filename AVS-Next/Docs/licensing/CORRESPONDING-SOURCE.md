<!-- SPDX-License-Identifier: GPL-3.0-only -->
# Next 1.0のソース・バイナリ配布手順

この手順は公開前の証拠をそろえるためのものです。管理用の正規差分ZIP、Managerの公開準備用ZIP、GitHubの自動 Source code ZIPを、そのまま実行ファイルに対応するソースとみなしません。

1. **固定**: 公開候補のコミット、Nextの正規マニフェストSHA-256、および対象OSごとのビルド設定を記録します。配布するバイナリから実際に含まれる依存・アセットを棚卸しし、上流版・ハッシュ・適用条件・著作権表示・改変有無・NOTICEを突き合わせます。
2. **権利と掲載対象**: 上流／社内での由来と権利者をファイル単位で確認します。GPLに適用する独自コードと、原ライセンスで再配布できる第三者コードや素材を分離します。未確認のもの、秘密情報、署名鍵、SDKやキャッシュをソース候補に入れません。欠ける部品を除いた場合、先にビルド構成を変え、候補からビルドしたものだけを配布します。
3. **対応するソース**: [GPLv3 §§1・5・6・10](https://gcc.gnu.org/onlinedocs/libstdc%2B%2B/manual/appendix_gpl.html)に従い、配布物を生成・インストール・実行・改変するのに必要な対象ソースと制御スクリプトを用意します。適用される例には特注のリンク対象、ロック、パッチ、生成規則やビルドスクリプトが含まれます。GPLが定めるシステムライブラリ等の例外や、該当するUser Productのインストール情報は別途判断します。個人の署名鍵の提供を前提にせず、必要な場合は受領者が自分の鍵で改変版を設置できる経路を検証します。クリーン環境から当該ソースと手順で再ビルドし、結果を残します。
4. **照合して提供**: オンライン配布では、同じリリースのバイナリの隣に、追加料金なく取得できる対応ソースとSHA-256を載せます（§6(d)を使う場合）。同じサーバーを使わない場合も、明確な案内と同等の取得手段を確保します。単なる開発ブランチのリンクでは代用しません。配布物ごとに契約上の追加制限、必要な署名／公証、実機結果を確認します。iOS/iPadOSは保留です。
5. **承認**: 権利・バイナリ対応・プラットフォーム条件の各記録を担当者が照合した後に公開を個別承認します。このコマンドが通るだけでは公開できることを意味しません。

## オフライン検査

Python 3.11+で実行します。既定の棚卸しはファイルを書き換えず、ライセンスの承認も行いません。

```sh
python -B Tools/license_release_gate.py . --details
python -B Tools/license_release_gate.py . --record /path/source-review.json --source-zip /path/next-source.zip
python -B Tools/license_release_gate.py . --record /path/source-review.json --source-zip /path/next-source.zip --binary-evidence /path/windows-review.json --binary /path/avs-windows.exe
```

`source-review.json` は `schema: 1`、`nextManifestSha256`、`reviewer`、`reviewReference`、`files` を持つ。 `files` はソースZIPと一致するパスごとの辞書で、各項目に `sha256`、`kind`（`avs-original`／`third-party`／`license-text`）、`terms`、`provenance`、`rightsHolder`、`noticeFiles`（同じZIP内のパスの配列）を置く。第三者項目には `upstream` も必要。原文の `terms` は `FSF-verbatim-license-text`、確認済みAVS独自コードは `GPL-3.0-only`。転用の可能性がパスから分かる項目やアセットは、独自コードの一括指定から保護する。どの区分でも、実際の許諾の確認は担当者が行う。

`*-review.json` は `schema: 1`、`target`（`windows`／`linux`／`android`／`macos`）、`nextManifestSha256`、`sourceZipSha256`、`binarySha256`、`sourceDownloadUrl`、および `signedReviewReference`、`resolvedDependencyInventoryReference`、`buildRecipeAndLocksReference`、`cleanBuildLogReference`、`correspondingSourceCompletenessReference`、`noticesAuditReference`、`distributionTermsReviewReference`、`installationInformationDecision` を持つ。これらは審査者が読む証拠への参照で、ツールはリンク先、署名、権利、ソースの完全性やURLの稼働を認証しない。実際の公開前にはその内容・到達性を確認する。

エラーは終了コード2。許諾履歴と公開に不要な内部資料をそのまま公開ZIPに同梱しないでください。今回の出力は公開承認済みのソースZIP／バイナリを含みません。

正規マニフェストと別管理のビルド用ロックや第三者の対応ソースを追加する場合は、権利確認を済ませ、`release-support/` 以下の各ファイルを `supplemental: true`・`bytes`・`sha256` で独立して記録します。公開用ソースZIPにこれらを入れても、開発用正規マニフェストを偽装しません。
