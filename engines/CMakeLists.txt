cmake_minimum_required(VERSION 3.24)
project(tts_studio_engines LANGUAGES C CXX)

# Every program links the same ggml DLLs, which one build produces together. The programs accept only
# the library files of their own build, see common/libraries.h.
set(AUDIOCPP_SOURCE_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../third_party/audio.cpp"
    CACHE PATH "audio.cpp source tree")
set(STUDIO_SOXR_DLL "" CACHE FILEPATH "soxr.dll, which audio.cpp loads to resample audio")
if(NOT WIN32 OR NOT EXISTS "${STUDIO_SOXR_DLL}")
    message(FATAL_ERROR "The engines build on Windows with STUDIO_SOXR_DLL set; run engines/build.ps1")
endif()

set(AUDIOCPP_MODEL_SET custom CACHE STRING "" FORCE)
set(AUDIOCPP_MODELS "qwen3_tts;index_tts2;irodori_tts;irodori_tts_v5;qwen3_asr;qwen3_forced_aligner" CACHE STRING "" FORCE)
set(AUDIOCPP_DEPLOYMENT_BUILD ON CACHE BOOL "" FORCE)
set(AUDIOCPP_BUILD_NATIVE_MODEL_MANAGER OFF CACHE BOOL "" FORCE)
set(AUDIOCPP_SHARED_GGML ON CACHE BOOL "" FORCE)
set(CMAKE_RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin")
# The audio.cpp sources are UTF-8, which MSVC does not assume under every system code page.
add_compile_options("$<$<COMPILE_LANGUAGE:C,CXX>:/utf-8>")
add_subdirectory("${AUDIOCPP_SOURCE_DIR}" audiocpp EXCLUDE_FROM_ALL)

add_library(studio_httplib STATIC "${AUDIOCPP_SOURCE_DIR}/external/cpp-httplib/httplib.cpp")
target_compile_features(studio_httplib PRIVATE cxx_std_17)
target_include_directories(studio_httplib PUBLIC "${AUDIOCPP_SOURCE_DIR}/external/cpp-httplib")

# The libraries the programs load, as <group>|<file>.
set(library_targets ggml-base ggml ggml-cpu)
set(libraries "core|$<TARGET_FILE:ggml-base>" "core|$<TARGET_FILE:ggml>" "core|$<TARGET_FILE:ggml-cpu>"
    "core|${STUDIO_SOXR_DLL}")
set(third_party_dlls "${STUDIO_SOXR_DLL}")
set(minimum_capability 0)
if(ENGINE_ENABLE_CUDA)
    find_package(CUDAToolkit REQUIRED)
    foreach(name cublasLt cublas)
        find_file(STUDIO_${name}_DLL NAMES "${name}64_${CUDAToolkit_VERSION_MAJOR}.dll"
            HINTS "${CUDAToolkit_BIN_DIR}" "${CUDAToolkit_BIN_DIR}/x64" NO_DEFAULT_PATH REQUIRED)
        list(APPEND libraries "cuda|${STUDIO_${name}_DLL}")
        list(APPEND third_party_dlls "${STUDIO_${name}_DLL}")
    endforeach()
    list(APPEND libraries "cuda|$<TARGET_FILE:ggml-cuda>")
    list(APPEND library_targets ggml-cuda)
    # The oldest GPU generation the kernels are compiled for; "native" compiles for the build machine only.
    get_directory_property(architectures DIRECTORY "${AUDIOCPP_SOURCE_DIR}" DEFINITION CMAKE_CUDA_ARCHITECTURES)
    foreach(architecture IN LISTS architectures)
        if(architecture MATCHES "^([0-9]+)" AND
           (minimum_capability EQUAL 0 OR CMAKE_MATCH_1 LESS minimum_capability))
            set(minimum_capability ${CMAKE_MATCH_1})
        endif()
    endforeach()
endif()

set(library_list "${CMAKE_CURRENT_BINARY_DIR}/library_list.inc")
add_custom_command(OUTPUT "${library_list}"
    COMMAND "${CMAKE_COMMAND}" "-DOUTPUT=${library_list}" "-DLIBRARIES=${libraries}"
        -P "${CMAKE_CURRENT_SOURCE_DIR}/common/library_list.cmake"
    DEPENDS ${library_targets} ${third_party_dlls} common/library_list.cmake
    VERBATIM)
add_library(studio_libraries STATIC common/libraries.cpp common/events.cpp "${library_list}")
target_compile_features(studio_libraries PRIVATE cxx_std_17)
target_compile_options(studio_libraries PRIVATE /W4)
target_include_directories(studio_libraries PUBLIC common PRIVATE "${CMAKE_CURRENT_BINARY_DIR}")
target_compile_definitions(studio_libraries PRIVATE
    STUDIO_CUDA_MAJOR=$<IF:$<BOOL:${ENGINE_ENABLE_CUDA}>,${CUDAToolkit_VERSION_MAJOR},0>
    STUDIO_MINIMUM_CAPABILITY=${minimum_capability})
target_link_libraries(studio_libraries PUBLIC engine_runtime PRIVATE cfgmgr32 delayimp)

function(studio_program name)
    add_executable(${name} ${ARGN})
    target_compile_features(${name} PRIVATE cxx_std_17)
    target_compile_options(${name} PRIVATE /W4)
    target_include_directories(${name} PRIVATE "${AUDIOCPP_SOURCE_DIR}/external/utf8proc")
    target_link_libraries(${name} PRIVATE studio_libraries engine_runtime utf8proc_vendor)
    # Loaded by common/libraries.cpp instead of by Windows, so that a missing or foreign file is reported.
    target_link_options(${name} PRIVATE /DELAYLOAD:ggml.dll /DELAYLOAD:ggml-base.dll)
    target_sources(${name} PRIVATE "${AUDIOCPP_SOURCE_DIR}/cmake/audiocpp_utf8.manifest")
    install(TARGETS ${name} RUNTIME DESTINATION .)
endfunction()

foreach(engine qwen3tts indextts irodori)
    studio_program(${engine} ${engine}/server.cpp ${engine}/synth.cpp)
    target_link_libraries(${engine} PRIVATE studio_httplib ws2_32)
endforeach()
target_sources(qwen3tts PRIVATE qwen3tts/speaker.cpp)
studio_program(speech-check speech-check/main.cpp)

# audio.cpp's own GGUF writer behind the check of the libraries. audio.cpp has a target and an output
# file of the same name.
add_library(gguf_tool OBJECT "${AUDIOCPP_SOURCE_DIR}/app/gguf/main.cpp")
target_compile_features(gguf_tool PRIVATE cxx_std_17)
target_compile_definitions(gguf_tool PRIVATE main=audiocpp_gguf_main)
target_include_directories(gguf_tool PRIVATE "${CMAKE_CURRENT_BINARY_DIR}/audiocpp/generated")
target_link_libraries(gguf_tool PRIVATE engine_runtime)
studio_program(gguf_writer gguf/main.cpp $<TARGET_OBJECTS:gguf_tool>)
set_target_properties(gguf_writer PROPERTIES OUTPUT_NAME audiocpp_gguf
    RUNTIME_OUTPUT_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/gguf")

foreach(target IN LISTS library_targets)
    install(FILES "$<TARGET_FILE:${target}>" DESTINATION .)
endforeach()
install(FILES ${third_party_dlls} DESTINATION .)
