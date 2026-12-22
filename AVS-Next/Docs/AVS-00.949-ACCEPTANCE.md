# AVS Next 00.949 追加の実機確認

1. **iOS画面全体:** ライブ配信ドックから画面キャプチャーを選択。画面全体を明示選択し、iOSのピッカーで承認してください。許可前・キャンセル時にキャプチャが作られないこと、表示が変化すること、停止で終了することを確認。iOS 27以降と対応SDKビルドが必要です。旧iOSの既存ReplayKitはAVS自身だけで、別アプリまたは全画面への無言切替はありません。旧iOS版の全画面には別途ユーザー始動のReplayKit Broadcast Upload Extensionの実装・署名・組み込み・検証が必要で、この更新には含めていません。
2. **音声:** 設定の「環境の導入・検証」内の「音声エンジン・音源の準備を確認（読み取りのみ）」を使用。診断では外部プロセスの起動、合成、ネット接続、音源取得をしません。導入は従来の許可・規約確認から行ってください。ファイルが揃った状態と実際のPCM試験は別です。VOICEVOXはOS対応CORE・辞書・VVM（デスクトップでは専用PythonとONNX）、Aivisはデスクトップ実行物・モデルまたはモバイル組込み日本語フロントエンド、BERT、ONNX、登録済みAIVMX、OpenUtauはデスクトップ実行物またはモバイル署名済みホストと許諾済み音源を必要とします。重音テト歌唱の準備と話し声風処理は別項目です。
3. **Comfy互換:** SolidMask（0.25、2×1）→MaskPreviewをつなぎ、PNGプレビューが2×1で#404040になることを確認。画像への変換ノードやPythonは不要です。任意カスタムノードや外部Pythonを追加実装していません。

Avalonia参照原本：Common/StudioSpeechProvidersR141ifix14a.cs, StudioAivisE10d1.cs, StudioOpenUtauAdmissionR141c1.cs, Common/ComfyImageService.cs。実ファイル・ライブラリ・ユーザーが選んだ実音源を検証してから各OSアダプターに接続する設計を適用しています。元のAVS共通実装と署名要件、公式モデルのライセンスを変更しません。

公式資料：
- https://developer.apple.com/documentation/screencapturekit/sccontentsharingpicker
- https://developer.apple.com/documentation/replaykit/rpsystembroadcastpickerview
- https://github.com/Comfy-Org/ComfyUI/blob/master/comfy_extras/nodes_mask.py

この版を起動・適用して実機確認する作業は利用者が行います。Manager最適化・OSS公開・ストア提出はしていません。
