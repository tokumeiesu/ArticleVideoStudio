"""Shader source/dispatch contract; not a substitute for actual impellerc."""
from pathlib import Path
import re,runpy,unittest
ROOT=Path(__file__).resolve().parents[1]
class Shards(unittest.TestCase):
    def test_generated_assets_and_abi(self):
        m=runpy.run_path(str(ROOT/'Tools/generate_photo_tone_shards.py'))
        template=(ROOT/'Tools/photo_tone402_source.frag').read_text()
        generated=m['generate'](template)
        pub=(ROOT/'Flutter/pubspec.yaml').read_text()
        loader=(ROOT/'Flutter/lib/photo_tone_programs.dart').read_text()
        expected=list(generated)
        self.assertEqual(re.findall(r'^    - shaders/(.*\.frag)$',pub,re.M),expected)
        self.assertEqual(re.findall(r"'shaders/(.*\.frag)'",loader),expected)
        self.assertEqual(sorted(p.name for p in (ROOT/'Flutter/shaders').glob('*.frag')),sorted(expected))
        uniforms=re.findall(r'^uniform .*?;',template,re.M)
        modes=[]
        for i,(name,group) in enumerate(m['GROUPS']):
            text=(ROOT/'Flutter/shaders'/(name+'.frag')).read_text()
            self.assertEqual(text,generated[name+'.frag'])
            self.assertEqual(re.findall(r'^uniform .*?;',text,re.M),uniforms)
            self.assertLessEqual(len(text.splitlines()),85)
            self.assertEqual([int(x) for x in re.findall(r'if\(uMode==(\d+)\.0\)',text)],list(group))
            self.assertIn(f'if(mode>={min(group)}&&mode<={max(group)})return {i};',loader)
            self.assertNotRegex(text,r'else if\(uMode')
            modes.extend(group)
        self.assertEqual(modes,list(range(1,20)))
    def test_painter_routes_actual_recipe(self):
        s=(ROOT/'Flutter/lib/image_canvas.dart').read_text()
        self.assertIn('toneProgram!.fragmentShader(recipe.shaderMode)',s)
        self.assertNotIn('ui.FragmentProgram? toneProgram',s)
        test=(ROOT/'Flutter/test/startup_shader_smoke_test.dart').read_text()
        self.assertIn('mode<=19',test);self.assertIn('programs.fragmentShader(mode)',test)
if __name__=='__main__':unittest.main(verbosity=2)
