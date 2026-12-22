<!-- SPDX-License-Identifier: GPL-3.0-only -->
# AVS向け SRTタイミング検査（独立候補）

Python 3.9以降、標準ライブラリのみ。 `python srtcheck.py example.srt` でオフライン検査。終了コードは0（警告のみを含む）、1（書式・時刻エラー）、2（ファイル読み込み・引数エラー）。重なりは警告、同時刻で切り替わる隣接区間は許可。UTF-8のBOMとCRLFに対応。入力は変更しません。厳密な時刻行のみ対象で、独自拡張は対象外です。 `python -B -m unittest -v` で試験。

来歴：番号・時刻・重なりを点検する仕様に基づき、今回新規作成。既存AVS実装や上流コードからの転用なし。サンプルも新規作成。GPL-3.0-onlyはこの独立コンポーネントの新規ファイルだけに適用し、AVS本体や既存配布物は対象外。[GPL原文](https://www.gnu.org/licenses/gpl-3.0.txt)をLICENSEに収録。AVSへの接続およびGitHub公開は未実施。
