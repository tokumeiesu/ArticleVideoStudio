"""Pinned Foundation VOICEVOX 0.16.4 pack catalog. Never modify base runtime inventory."""
import hashlib,json,pathlib,zipfile,os,sys
PACKS={0: ('917e592cae92a02fb7668bd9e168df4e39c8ab2f5302c2be71906c70ec4e2df2', '四国めたん / ずんだもん / 春日部つむぎ / 雨晴はう'), 1: ('8df20815be9a84a4b4723b9e778d2ef6a4df277e4872fe9efe29676a60e02774', '冥鳴ひまり'), 2: ('4c97ff029895a819cee3ad431a77284d6af7e097ac42faa5af1c87d2bc5a9b5c', '九州そら'), 3: ('be05ba9a196bc5acc298daa2c85de1188f0795b46422581437e2b07071963e03', '波音リツ / 中国うさぎ'), 4: ('da5aaad87d5b7ea5b346def2e610cc63e64a90088bb0fc2d27fb63a622113953', '玄野武宏 / 剣崎雌雄'), 5: ('487856083c347e298b0b9bdabfc278dc14240c9365a7a0e4870aea965ce7b4d1', '四国めたん・ずんだもん・九州そら（ささやき等）'), 6: ('94f37ddfe76b8bc203642b6a38e071bee236a9409344a6392155b684e02611c3', 'No.7'), 7: ('d2201fa4ea5265cdf371fedf98de5a55c8c2802551289917ce6c58b125236b3e', '後鬼'), 8: ('bde9cb507f62277a176cc2c7182db686294028d2adff4d3a49c39dd1498f2fed', 'WhiteCUL'), 9: ('5145551d31ed4fab14d7921aafdd2db5c9e90da40d5b59f9418ee435c400c2fa', '白上虎太郎'), 10: ('b5f8a97c0b6be2b8eaa6f2c1af88b2e06f9072bb82dddd4e1b3a05e9de0c04d4', '玄野武宏（追加スタイル） / ちび式じい'), 11: ('46c209914812c13b1717331701d76491708448f90c7f8e87b5b286e5ca91341e', '櫻歌ミコ / ナースロボ＿タイプＴ'), 12: ('5961b7f7eecec1be9eb38c0868898483d9582e490e9d9631dca9ea5018bd0e70', '†聖騎士 紅桜† / 雀松朱司 / 麒ヶ島宗麟'), 13: ('f083dd1c3b67091fbbf1839c97d0cf817dbfae40ddc4fa8e88236ce6e2abe55d', '春歌ナナ / 猫使アル / 猫使ビィ'), 14: ('baab280d80769f1d8fd5aead07137c5ed1b5e61acc5f0e26dff53439e907d085', '栗田まろん / あいえるたん / 満別花丸 / 琴詠ニア'), 15: ('1caa2a42417f6b9bbb1a3c8ec1370724d7e153862b4d12f8c317c4e37cea786f', '青山龍星 / もち子さん / 小夜/SAYO / ずんだもん（追加スタイル）'), 16: ('0fdfec981ba226478d0e3d8966e5418096c6fa64f354978e3ce8efe345cedbaf', '後鬼（追加スタイル）'), 17: ('20c566e53da6f3c1ea082afc8288ab684165dbce0847397b40f006c5b58f7f68', 'Voidoll'), 18: ('fbd69ebf1775e5e44e39db8580584601822686d0abd0383dee01dd3a0a5ffc9d', 'ぞん子 / 中部つるぎ'), 19: ('d6c8096606d462a26c7e7b093e0eab4452e52efd42af29e9cdc989e022ea9f0e', '離途 / 黒沢冴白'), 20: ('76838e388d3c0bb5bfae7423077132c3a7b1bd9bffd7a2b581b2cc292d1c48d7', 'ユーレイちゃん'), 21: ('da1172da295f89e9733cde36468365f573133e1903a4fe9cd47b2ba4bdadbeac', '東北ずん子 / 東北きりたん / 東北イタコ / 猫使（追加スタイル）'), 22: ('4b7f2ab58a14f163c95b4896ccf5116aa8bbf4adaf2b18632acbb279cca357c5', 'あんこもん'), 23: ('a5862259a0a3173a15fe83b56817f6e66386b5059864889d69b0a1a0b43f281f', 'あんこもん（ささやき）'), 24: ('7a80eac3f27d33e45ac1c23534f9e5c5967a29f4d5ec28b898fc453871f1c341', '夜語トバリ / 暁記ミタマ / 里石ユカ')}
def digest(p):
 with p.open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest() if hasattr(hashlib,'file_digest') else _digest(f)
def _digest(f):
 h=hashlib.sha256()
 for b in iter(lambda:f.read(1024**2),b''):h.update(b)
 return h.hexdigest()
def metadata(p):
 with zipfile.ZipFile(p) as z:
  info=z.getinfo('metas.json')
  if not 0<info.file_size<=1024**2:raise ValueError('VVM metadata limit')
  rows=json.loads(z.read(info))
 out=[];seen=set()
 for r in rows:
  styles=[]
  for s in r['styles']:
   if s.get('type','talk')!='talk':continue
   sid=s['id']
   if type(sid)!=int or not 0<=sid<=2147483647 or sid in seen:raise ValueError('VVM style conflict')
   seen.add(sid);styles.append({'id':sid,'name':s['name'],'type':'talk'})
  if styles:out.append({'name':r['name'],'styles':styles})
 if not out:raise ValueError('No talk styles')
 return out
def entry(root,n,require_ready=True):
 sha,name=PACKS[n];p=root/'packs433'/f'{n}.vvm';r=p.with_suffix('.ready')
 if p.parent.is_symlink() or p.is_symlink() or not p.is_file():return None
 if require_ready and (r.is_symlink() or not r.is_file() or r.read_text(encoding="utf-8")!=sha+':'+str(p.stat().st_size)+':'+str(p.stat().st_mtime_ns)):return None
 rows=metadata(p);ids={s['id'] for row in rows for s in row['styles']}
 return p,sha,rows,ids,name
def entries(root,target):
 base=target/'voicevox/0.vvm'
 # Installer writes Japanese credit as UTF-8, independent of Windows ANSI locale.
 manifest=json.loads((target/'voicevox/manifest.json').read_text(encoding='utf-8'))
 base_row=next((m for m in manifest['models'] if m['file']=='0.vvm'),None)
 if base_row is None:raise ValueError('VOICEVOX base VVM identity missing')
 base_sha=base_row['sha256'];rows=metadata(base)
 out=[(base,base_sha,rows,{s['id'] for row in rows for s in row['styles']},PACKS[0][1])]
 seen=set(out[0][3])
 for n in PACKS:
  if n==0:continue
  try:
   e=entry(root,n)
   if e is None:continue
   if seen&e[3]:raise ValueError('VVM style conflict across packs')
  except (OSError,ValueError,KeyError,TypeError,zipfile.BadZipFile) as exc:
   print(f'VOICEVOX pack {n}: {type(exc).__name__}: {exc}',file=sys.stderr,flush=True)
   continue
  seen|=e[3];out.append(e)
 return out
