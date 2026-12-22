"""Exact legacy source inspection and source-wiring checks, not runtime certification."""
import hashlib, json, sys, zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
legacy=Path(sys.argv[2]); handoff=Path(sys.argv[1])
files={
 'StudioLiveInputViewL39u2.cs':['ループレーン（合成映像）','画面全体','アプリ／ウィンドウ','ゲームキャプチャ','カメラ／キャプチャーボード','ネットワーク映像','DistinctBy(key)'],
 'WorkspaceWindow.LiveOutputR141h7.cs':['選択したソースをループレーンへ追加','ShiftTrackLayersForInsertionV129(0)','入力を解除しました。レーンは保持します。','RunAssetTransactionV12223'],
 'WorkspaceWindow.InputDockR141g1.cs':['映像・音声入力','マイク','システム音声','停止中'],
 'StudioLiveAudioViewL39u2b.cs':['マイク','システム音声','タイムライン音声','共通出力'],
 'StudioLiveOutputViewL39u.cs':['配信のみ停止','録画のみ停止','同じ配信先へ再接続'],
}
with zipfile.ZipFile(handoff) as z:
    manifest=json.loads(z.read('Source/Common/avs.project.json'))
    for name, markers in files.items():
        data=z.read('Source/Common/'+name)
        assert data==(legacy/'Common'/name).read_bytes()
        # The immutable source manifest and handoff export also cover these files.
        for m in markers: assert m in data.decode('utf-8-sig'),(name,m)
        print('[PASS] exact legacy source',name,hashlib.sha256(data).hexdigest())
core=(ROOT/'Core/avs_core/src/lib.rs').read_text(); source=(ROOT/'Core/avs_core/src/media_source.rs').read_text(); ui=(ROOT/'Flutter/lib/media_source_dock.dart').read_text(); main=(ROOT/'Flutter/lib/main.dart').read_text(); registry=(ROOT/'Flutter/lib/dock_registry.dart').read_text()
assert 'AddPoolMediaSource' in core and 'expected_tick==self.tick&&start==expected_tick' in core and 'media_source::add_from_pool' in core
reuse=source.split('pub(super) fn add_from_pool',1)[1].split('/// Order',1)[0]
assert 'probe(&a.path,p.tick_rate)' in reuse and 'kind==a.kind.as_str()' in reuse and 'place(p,asset.to_owned(),name,start,duration,true)' in reuse
assert 'p.assets.push' not in reuse and 'p.lanes.insert(0' in source and 'next_media_source' in source
assert 'poolMediaSourceCandidate' in ui and 'choosePoolMediaSource' in ui and '取得アダプター未接続' in ui
assert "'op':'add_pool_media_source'" in main and "'expected_tick':start" in main and "DockRole.input:(_)=>inputDock()" in main and "DockRole.live:(_)=>liveDock()" in main
assert "'映像・音声入力':DockRegistration(DockRole.input" in registry
assert 'pool_source_reuses_asset_and_one_undo_preserves_metadata' in source and 'pool chooser filters, selects and returns only asset identity' in (ROOT/'Flutter/test/media_source_dock_test.dart').read_text()
print('[PASS] shared pool reference / revision and tick guard / ordinary loop lane / registered input dock / regression source wiring (static)')
