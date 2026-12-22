from pathlib import Path
import json,runpy,unittest
r=Path(__file__).resolve().parents[1]
parse=runpy.run_path(str(r/'Flutter/assets/environment/whisper_job.py'))['parse_result']
def data(*rows):
    return json.dumps({'transcription':[{'text':t,'offsets':{'from':a,'to':b}} for a,b,t in rows]})
class Test(unittest.TestCase):
    def test_exact_sample_and_padded_tail(self):
        r=parse(data((0,1050,' first '),(1050,9000,' second '),(9000,10000,' padded text ')),80007)
        self.assertEqual(r,{'segments':[{'start':0.0,'end':1.05,'text':'first'},
            {'start':1.05,'end':80007/16000,'text':'second'}],'tail_trimmed':1,'tail_discarded':1})
    def test_clean_segments_unchanged_and_empty_job_possible(self):
        r=parse(data((0,120,'first'),(120,230,'second')),16000)
        self.assertEqual((r['tail_trimmed'],r['tail_discarded']), (0,0))
        self.assertEqual(r['segments'][-1]['end'],.23)
        self.assertEqual(parse(data((1010,2000,'pad')),16000)['segments'],[])
    def test_invalid_ranges_are_not_repaired(self):
        for rows in ([(0,35010,'too far')],[(0,250,'first'),(100,500,'overlap')],
                     [(150,0,'reversed')],[(1,20,'off grid')], [(-10,50,'negative')]):
            with self.assertRaises(ValueError):parse(data(*rows),80000)
if __name__=='__main__':unittest.main()

