"""Compile the actual build overlay against a synthetic scheduler (not real GPU)."""
import pathlib, subprocess, tempfile, unittest, re
ROOT=pathlib.Path(__file__).resolve().parents[1]
ASSETS=ROOT/'Flutter/assets/environment/diffusion'
OVERLAY=ASSETS/'AvsSchedulerProof539.cmake'
# Frozen fixture for the known upstream scheduler branch, not generated from the patch.
OLD='''        if (sd_get_backend_eval_callback() != nullptr && !multi_device_eval_callback_warned) {
            LOG_WARN("%s: eval callback is not supported with the backend scheduler; ignoring", get_desc().c_str());
            multi_device_eval_callback_warned = true;
        }
        status = ggml_backend_sched_graph_compute(scheduler, graph);'''
CPP=r'''
#include <cassert>
#include <stdexcept>
#include <string>
#include "AvsGpuProof537.h"
using sd_graph_eval_callback_t=bool(*)(ggml_tensor*,bool,void*);
struct Scheduler {Device* assigned;sd_graph_eval_callback_t cb=nullptr;void* data=nullptr;};
using ggml_backend_sched_t=Scheduler*;
struct Graph {ggml_tensor* t;int mode;};
static sd_graph_eval_callback_t callback=nullptr;static void* user=nullptr;
static auto sd_get_backend_eval_callback(){return callback;}
static auto sd_get_backend_eval_callback_data(){return user;}
static auto ggml_backend_sched_get_tensor_backend(Scheduler* s,ggml_tensor*){return s->assigned;}
static auto ggml_backend_get_device(Device* d){return d;}
static void ggml_backend_sched_set_eval_callback(Scheduler* s,sd_graph_eval_callback_t c,void* d){s->cb=c;s->data=d;}
static int ggml_backend_sched_graph_compute(Scheduler* s,Graph* graph){
  if(graph->mode==3)throw std::runtime_error("fixture");
  if(s->cb && s->cb(graph->t,true,s->data) && graph->mode!=1){
    if(graph->mode==2)s->assigned=nullptr;
    s->cb(graph->t,false,s->data);
  }
  return graph->mode==4?-1:0;
}
#define LOG_WARN(...) ((void)0)
static std::string get_desc(){return "fixture";}
static int execute(Scheduler* scheduler,Graph* graph){
    int status=-1;bool multi_device_eval_callback_warned=false;
    if(scheduler){
OLD_BLOCK
    }
    return status;
}
extern int run_fixture(){
  Device gpu{"Vulkan0",1},cpu{"CPU",0},other{"Vulkan1",1};
  ggml_tensor t{GGML_OP_MUL_MAT,&gpu,nullptr};
  Scheduler s{&gpu}; Graph g{&t,0};
  AvsGpuProof537 p{"Vulkan0"};callback=avs_gpu_observe537;user=&p;
  assert(execute(&s,&g)==0 && p.completed && !s.cb && !s.data);
  for(int mode:{1,2,3,4}){
    p={"Vulkan0"};s.assigned=&gpu;g.mode=mode;
    try{int status=execute(&s,&g);assert(status==(mode==4?-1:0));}catch(const std::runtime_error&){assert(mode==3);}
    assert(!s.cb && !s.data && !p.pending);
    if(mode!=4)assert(!p.completed);
  }
  g.mode=0;
  for(Device* assigned:{&cpu,&other,static_cast<Device*>(nullptr)}){
    p={"Vulkan0"};s.assigned=assigned;assert(execute(&s,&g)==0 && !p.completed && !s.cb && !s.data);
  }
  p={"Vulkan0"};s.assigned=&gpu;callback=nullptr;user=nullptr;
  assert(execute(&s,&g)==0 && !p.completed && !s.cb && !s.data);
  return 0;
}
'''
GGML='''#pragma once
struct Device {const char* name;int type;};
constexpr int GGML_BACKEND_DEVICE_TYPE_GPU=1,GGML_BACKEND_DEVICE_TYPE_IGPU=2,GGML_OP_MUL_MAT=1;
struct ggml_tensor {int op;Device* buffer;ggml_tensor* view_src;};
inline Device* ggml_backend_buffer_get_type(Device* d){return d;}
inline Device* ggml_backend_buft_get_device(Device* d){return d;}
inline const char* ggml_backend_dev_name(Device* d){return d->name;}
inline int ggml_backend_dev_type(Device* d){return d->type;}
'''
class SchedulerProof(unittest.TestCase):
 def fixture(self,root,code):
  src=root/'src';runner=src/'src/core/ggml_runner.cpp';runner.parent.mkdir(parents=True);runner.write_text(code)
  (src/'ggml.h').write_text(GGML);(src/'ggml-backend.h').write_text('#include "ggml.h"\n')
  (src/'CMakeLists.txt').write_text('file(GLOB sources "src/core/*.cpp")\nadd_library(stable-diffusion STATIC ${sources})\ntarget_include_directories(stable-diffusion PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}" "'+ASSETS.as_posix()+'")\n')
  (root/'main.cpp').write_text('extern int run_fixture();int main(){return run_fixture();}')
  (root/'CMakeLists.txt').write_text('cmake_minimum_required(VERSION 3.22)\nproject(fixture LANGUAGES CXX)\nset(CMAKE_CXX_STANDARD 17)\nadd_subdirectory(src)\ninclude("'+OVERLAY.as_posix()+'")\navs_scheduler_proof539("${CMAKE_CURRENT_SOURCE_DIR}/src")\nadd_executable(fixture main.cpp)\ntarget_link_libraries(fixture PRIVATE stable-diffusion)\n')
  return runner
 def configure(self,root):return subprocess.run(['cmake','-S',str(root),'-B',str(root/'build')],capture_output=True,text=True,timeout=30)
 def test_real_overlay_build_and_execution(self):
  with tempfile.TemporaryDirectory() as td:
   root=pathlib.Path(td);code=CPP.replace('OLD_BLOCK',OLD);runner=self.fixture(root,code)
   result=self.configure(root);self.assertEqual(result.returncode,0,result.stdout+result.stderr)
   result=subprocess.run(['cmake','--build',str(root/'build')],capture_output=True,text=True,timeout=45);self.assertEqual(result.returncode,0,result.stdout+result.stderr)
   subprocess.run([str(root/'build/fixture')],check=True,timeout=10)
   self.assertEqual(runner.read_text(),code);self.assertIn('AvsSchedEval539',(root/'build/avs539/ggml_runner.cpp').read_text())
 def test_reject_changed_or_duplicate_anchor(self):
  for code in (CPP.replace('OLD_BLOCK',OLD.replace('ignoring','skipping')),CPP.replace('OLD_BLOCK',OLD+'\n'+OLD)):
   with tempfile.TemporaryDirectory() as td:
    root=pathlib.Path(td);runner=self.fixture(root,code);result=self.configure(root)
    self.assertNotEqual(result.returncode,0);self.assertIn('pinned callback block changed',result.stderr);self.assertEqual(runner.read_text(),code)
 def test_all_accelerated_builds_and_revision(self):
  for name in ('Flutter/assets/environment/diffusion/CMakeLists.txt','Adapters/Android/Diffusion291.cmake.txt'):
   self.assertIn('avs_scheduler_proof539("${AVS_SD_SOURCE}")',(ROOT/name).read_text())
  ios=(ROOT/'Adapters/iOS/Diffusion290.cmake.txt').read_text()
  self.assertIn('avs_scheduler_proof539_legacy_header("${AVS_SD_SOURCE}" "${AVS_SD_PATCHED}")',ios)
  self.assertIn('add_subdirectory("${AVS_SD_PATCHED}" sd-build)',ios)
  self.assertIn('NOT TARGET ggml-metal',ios)
  self.assertIn('avs_scheduler_proof539_callback(after sched gf)',OVERLAY.read_text())
  self.assertIn('diffusion/AvsSchedulerProof539.cmake',(ROOT/'Flutter/lib/environment_diffusion.dart').read_text())
  self.assertIn('proof539',(ROOT/'Flutter/assets/environment/diffusion_job.py').read_text())
  self.assertNotIn('proof537',(ROOT/'Flutter/assets/environment/diffusion_job.py').read_text())
if __name__=='__main__':unittest.main(verbosity=2)
