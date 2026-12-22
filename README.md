# ArticleVideo Studio

> **Cross-platform AI-powered video editor for collaborative human-AI creation.**  
> 人間とAIが共通のタイムラインを操作し、GUIと自然言語によって動画を共同制作することを目指すマルチプラットフォーム動画編集プロジェクトです。

[![Releases](https://img.shields.io/github/v/release/tokumeiesu/ArticleVideoStudio?include_prereleases&label=preview)](https://github.com/tokumeiesu/ArticleVideoStudio/releases)
[![Issues](https://img.shields.io/github/issues/tokumeiesu/ArticleVideoStudio)](https://github.com/tokumeiesu/ArticleVideoStudio/issues)
[![note](https://img.shields.io/badge/note-紹介記事を読む-41c9b4?style=flat)](https://note.com/tokumeiesu/n/ndef264c7dc0d)

---

## Overview / 概要

ArticleVideo Studio は、記事取得・スライド生成・音声合成・画像/3D/2D編集・DAW・ローカルAI生成・ライブ配信といったワークスペースを、**単一のタイムライン上にクリップとして統合**する動画制作アプリです。

詳しいコンセプトやUI構成については、以下の紹介記事もあわせてご覧ください。  
- **紹介記事 (note):** [AIにヤバいアプリ作らせてみた。｜S太郎](https://note.com/tokumeiesu/n/ndef264c7dc0d)

> [!NOTE]
> 本リポジトリは現在**早期プレビュー版（バイナリ配布・フィードバック受付）**です。  
> すべての機能が完成・検証済みというわけではありません。重要なデータは必ずバックアップのうえでお試しください。

---

## Feature Status / 機能・実装状況

構想・開発中の機能を含みます。現在のステータスは以下の通りです。

| Category / 機能 | Description / 内容 | Status / 状態 |
| :--- | :--- | :---: |
| **Timeline / タイムライン** | 動画カット編集、速度変更、各種クリップの統合 | 🟡 Preview |
| **Image Editor / 画像編集** | Photoshop風の画像編集ワークスペース | 🟡 Preview |
| **TTS / 音声読み上げ** | VOICEVOX / AivisSpeech 連携 | 🟡 Preview |
| **Article Fetch / 記事取得** | URLからの記事取得・スライド反映 | 🟡 Preview |
| **Transcription / 文字起こし** | Whisper を用いた音声認識 | 🟡 Preview |
| **MV / Jizura連携** | MV制作支援・Jizura互換ワークスペース | 🟡 Preview |
| **3D Modeling / 3D編集** | Blender風 / Nomad Sculpt風の切り替え | 🟡 Preview |
| **DAW / 楽曲制作** | 重音テト・楽器・VSTプラグイン対応 | 🟡 Preview |
| **2D / Live2D** | NijiLive互換の2D制作・トラッキング | 🟡 Preview |
| **Live Streaming / 配信** | 画面キャプチャ・YouTubeライブ配信 | 🟡 Preview |
| **Node AI / AI生成** | cpp系・ComfyUI互換ノードベース | 🟡 Preview |
| **Local LLM / AI編集** | GGUFモデル読み込みによる自然言語編集 | 🟡 Preview |

> 凡例: 🟢 Implemented（動作確認済） / 🟡 Preview（実装中・一部未検証） / ⚪ Planned（構想）

---

## Platform Compatibility / 対応OS・動作確認状況

| Platform | Package | Status | Notes / 備考 |
| :--- | :--- | :---: | :--- |
| **Android (ARM64)** | `.apk` | 🟢 Launch confirmed | 実機1台で起動確認済（全機能保証なし） |
| **Windows (x64)** | `.exe` | 🟡 Built / Untested | インストーラー未署名（SmartScreen警告の可能性あり） |
| **Linux (amd64)** | `.AppImage` | 🟡 Built / Untested | 実行権限の付与が必要 |
| **macOS** | `.dmg` | 🟡 Published / Untested | 未署名・ゲートキーパー警告の可能性あり |
| **iOS** | `.ipa` | 🟡 Published / Untested | サイドロード（AltStore / SideStore 等）が必要 |

---

## Installation / インストール

最新ビルドは [Releases ページ](https://github.com/tokumeiesu/ArticleVideoStudio/releases) からダウンロードできます。

### Android (ARM64)
1. 最新の `.apk` をダウンロードし、対応する ARM64 Android 端末にインストールしてください。

### Windows (x64)
1. 最新の `.exe` インストーラーをダウンロードして実行してください。
2. ※現在コード署名がないため、Windows SmartScreen が表示される場合があります。配布元のハッシュ（SHA256）を確認のうえ、自己責任で実行してください。

### Linux (amd64 / AppImage)
ダウンロードした `.AppImage` に実行権限を付与して起動してください。
```bash
chmod +x ArticleVideoStudio*.AppImage
./ArticleVideoStudio*.AppImage
```

### macOS (.dmg)
1. 最新の `.dmg` をダウンロードして開き、アプリケーションフォルダへドラッグ＆ドロップしてください。
2. ※現在コード署名がないため、初回起動時にセキュリティ警告が出る場合があります。システム設定の「プライバシーとセキュリティ」等から自己責任で許可してください。

### iOS (.ipa)
1. 最新の `.ipa` をダウンロードし、AltStore / SideStore 等のサイドロードツールを使用してインストールしてください。

> [!IMPORTANT]
> AIモデル本体（GGUF等）や外部AIランタイムはアプリに同梱されていません。別途ご用意ください。

---

## Source Code & License / ソースコードとライセンス

- **フォークして実行できる公開ソース:** [SRTタイミング検査ツール](tools/srt-timing-check/)（GPL-3.0-only、Python標準ライブラリのみ）。AVS本体の全ソース公開ではありません。

- **ソースコード:** 完全なアプリケーションのソースコードは現在公開準備中です。GitHubが自動生成するソースアーカイブには、現時点のリポジトリ内容（ドキュメント類）のみが含まれます。
- **ライセンス:** **未設定（All Rights Reserved）**。現時点ではオープンソースライセンスは付与されていません。無断再配布・商用利用・改変はご遠慮ください。ライセンス方針が確定次第、本セクションおよび `LICENSE` ファイルを更新します。

---

## Feedback & Contributing / フィードバック

不具合報告や機能改善の提案は [GitHub Issues](https://github.com/tokumeiesu/ArticleVideoStudio/issues) からお願いします。  
報告時は以下を記載していただけると調査がスムーズです。

- 利用OS / 端末名
- ダウンロードしたリリースバージョン
- 発生手順・スクリーンショット（あれば）

詳細は [CONTRIBUTING.md](CONTRIBUTING.md) / [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md) / [SECURITY.md](SECURITY.md) をご参照ください。

---

ArticleVideo Studio — *Human creativity meets AI-assisted editing.*
