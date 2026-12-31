function(avs_scheduler_proof539_callback output sched graph)
  set(template [=[        // AVS539: observe the scheduler's assigned device, not just a buffer.
        struct AvsSchedEval539 {
            ggml_backend_sched_t scheduler;
            sd_graph_eval_callback_t callback;
            void* data;
        } eval539{@sched@, sd_get_backend_eval_callback(), sd_get_backend_eval_callback_data()};
        auto observe539 = +[](ggml_tensor* t, bool ask, void* user) -> bool {
            auto& e = *static_cast<AvsSchedEval539*>(user);
            if (!e.callback) return !ask;
            auto backend = t ? ggml_backend_sched_get_tensor_backend(e.scheduler, t) : nullptr;
            auto type = t && t->buffer ? ggml_backend_buffer_get_type(t->buffer) : nullptr;
            auto dev = type ? ggml_backend_buft_get_device(type) : nullptr;
            // The callback is only evidence when the scheduler assignment and
            // actual output buffer agree. Clear pending evidence on a mismatch.
            if (!backend || !dev || ggml_backend_get_device(backend) != dev) {
                if (!ask) e.callback(nullptr, false, e.data);
                return !ask;
            }
            return e.callback(t, ask, e.data);
        };
        struct AvsSchedReset539 {
            AvsSchedEval539& eval;
            ~AvsSchedReset539() {
                ggml_backend_sched_set_eval_callback(eval.scheduler, nullptr, nullptr);
                if (eval.callback) eval.callback(nullptr, false, eval.data);
            }
        } reset539{eval539};
        ggml_backend_sched_set_eval_callback(@sched@, eval539.callback ? observe539 : nullptr,
                                              eval539.callback ? &eval539 : nullptr);
        status = ggml_backend_sched_graph_compute(@sched@, @graph@);]=])
  string(CONFIGURE "${template}" after @ONLY)
  set(${output} "${after}" PARENT_SCOPE)
endfunction()

# Apply only to the pinned, verified upstream checkout's build graph. Never
# modify that checkout: configure a build-local translation unit instead.
function(avs_scheduler_proof539 source)
  set(original "${source}/src/core/ggml_runner.cpp")
  if(NOT TARGET stable-diffusion OR NOT EXISTS "${original}")
    message(FATAL_ERROR "AVS scheduler proof: pinned runner missing")
  endif()
  get_target_property(sources stable-diffusion SOURCES)
  list(FIND sources "${original}" index)
  if(index LESS 0)
    message(FATAL_ERROR "AVS scheduler proof: pinned runner not in target")
  endif()
  file(READ "${original}" code)
  set(before [=[        if (sd_get_backend_eval_callback() != nullptr && !multi_device_eval_callback_warned) {
            LOG_WARN("%s: eval callback is not supported with the backend scheduler; ignoring", get_desc().c_str());
            multi_device_eval_callback_warned = true;
        }
        status = ggml_backend_sched_graph_compute(scheduler, graph);]=])
  avs_scheduler_proof539_callback(after scheduler graph)
  string(FIND "${code}" "${before}" first)
  string(FIND "${code}" "${before}" last REVERSE)
  if(first LESS 0 OR NOT first EQUAL last)
    message(FATAL_ERROR "AVS scheduler proof: pinned callback block changed; refusing unverified patch")
  endif()
  string(REPLACE "${before}" "${after}" patched "${code}")
  set(generated "${CMAKE_CURRENT_BINARY_DIR}/avs539/ggml_runner.cpp")
  file(MAKE_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/avs539")
  file(WRITE "${generated}" "${patched}")
  # Preserve all other original target sources and compile properties. The
  # upstream file is an absolute path from file(GLOB); mark it noncompilable.
  set_source_files_properties("${original}" TARGET_DIRECTORY stable-diffusion PROPERTIES HEADER_FILE_ONLY TRUE)
  target_sources(stable-diffusion PRIVATE "${generated}")
  target_include_directories(stable-diffusion PRIVATE "${source}/src/core")
  set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${original}")
endfunction()

# e92e86f implements GGMLRunner inline in ggml_extend.hpp. Preserve the
# pinned checkout, and apply the same callback, buffer-device evidence and
# RAII reset to only the build-local source mirror.
function(avs_scheduler_proof539_legacy_header source mirror)
  set(relative "src/core/ggml_extend.hpp")
  set(original "${source}/${relative}")
  if(NOT EXISTS "${original}" OR IS_SYMLINK "${original}")
    message(FATAL_ERROR "AVS scheduler proof: pinned legacy runner missing")
  endif()
  file(SHA256 "${original}" original_hash)
  if(NOT original_hash STREQUAL "f6d0306ffb5b8d8acc84427e6cb169e1cc98a0650e51e861242759e8e800cb6b")
    message(FATAL_ERROR "AVS scheduler proof: unexpected legacy runner checksum")
  endif()
  file(READ "${original}" code)
  set(before [=[            if (sd_get_backend_eval_callback() != nullptr && !multi_device_eval_callback_warned) {
                LOG_WARN("%s: eval callback is not supported with the backend scheduler; ignoring",
                         get_desc().c_str());
                multi_device_eval_callback_warned = true;
            }
            status = ggml_backend_sched_graph_compute(sched, gf);]=])
  string(FIND "${code}" "${before}" first)
  string(FIND "${code}" "${before}" last REVERSE)
  if(first LESS 0 OR NOT first EQUAL last)
    message(FATAL_ERROR "AVS scheduler proof: pinned legacy callback block changed")
  endif()
  avs_scheduler_proof539_callback(after sched gf)
  string(REPLACE "
" "
    " after "${after}")
  string(REPLACE "${before}" "    ${after}" patched "${code}")
  file(MAKE_DIRECTORY "${mirror}")
  file(COPY "${source}/" DESTINATION "${mirror}")
  file(WRITE "${mirror}/${relative}" "${patched}")
  message(STATUS "AVS scheduler proof: verified legacy source overlay")
endfunction()
