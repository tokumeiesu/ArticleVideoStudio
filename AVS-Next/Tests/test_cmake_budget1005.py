import sys,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'Tools'))
from build_speed import cmake_jobs
class CmakeJobs(unittest.TestCase):
 def test_default_and_cpu(self):
  self.assertEqual(cmake_jobs(6,environ={},cpus=4),4)
 def test_manager_low_ram_setting(self):
  self.assertEqual(cmake_jobs(6,environ={'CMAKE_BUILD_PARALLEL_LEVEL':'1','AVS_NEXT_BUILD_JOBS':'4'},cpus=16),1)
 def test_invalid_cannot_expand_default(self):
  self.assertEqual(cmake_jobs(4,environ={'CMAKE_BUILD_PARALLEL_LEVEL':'-2','AVS_NEXT_BUILD_JOBS':'97'},cpus=16),4)
if __name__=='__main__':unittest.main()
