<!-- SPDX-License-Identifier: GPL-3.0-only -->
# iOS App Store / Google Play 提出準備

1. **開発用成果物とストア用成果物を分ける**。iOSの未署名 .app とAndroid通常APKは提出しない。Windows+WSL+xtoolとWindowsの既存Android開発環境は変更しない。
2. **最初は内部テスト**。ストア側のアプリIDは既存版との互換性を確認してから固定。iOSは [手順](iOS-App-Store-Preparation-ja.md)と [証拠のひな形](iOS-review-template.json)、Androidは [Play手順](../Google-Play-Preparation-ja.md) を使う。
3. **同じ成果物を使って確認する**。公開するバイナリと、書き出す対応ソース、権利記録、データ流・ポリシー記載をSHAで紐付ける。IPA/AABで公開・実機配信の結果が異なるため、それぞれ検証する。

**現時点は提出保留**: 完全なiOS署名済みIPA、AndroidのAVS署名済みAAB、権利・プライバシーの最終照合、ストア側の審査と実機結果が未確認。既存アプリや試験環境を削除しない。
