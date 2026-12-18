cmake_minimum_required(VERSION 3.24)
project(irodori LANGUAGES C CXX)

set(AUDIOCPP_SOURCE_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../../third_party/audio.cpp"
    CACHE PATH "audio.cpp source tree")
set(AUDIOCPP_MODEL_SET custom CACHE STRING "" FORCE)
set(AUDIOCPP_MODELS "irodori_tts;irodori_tts_v5" CACHE STRING "" FORCE)
set(AUDIOCPP_DEPLOYMENT_BUILD ON CACHE BOOL "" FORCE)
set(AUDIOCPP_BUILD_NATIVE_MODEL_MANAGER OFF CACHE BOOL "" FORCE)
set(BUILD_SHARED_LIBS OFF CACHE BOOL "" FORCE)
# The audio.cpp sources are UTF-8, which MSVC does not assume under every system code page.
if(MSVC)
    add_compile_options("$<$<COMPILE_LANGUAGE:C,CXX>:/utf-8>")
endif()
add_subdirectory("${AUDIOCPP_SOURCE_DIR}" audiocpp EXCLUDE_FROM_ALL)

add_library(studio_httplib STATIC "${AUDIOCPP_SOURCE_DIR}/external/cpp-httplib/httplib.cpp")
target_compile_features(studio_httplib PRIVATE cxx_std_17)
target_include_directories(studio_httplib PUBLIC "${AUDIOCPP_SOURCE_DIR}/external/cpp-httplib")

add_executable(irodori server.cpp synth.cpp)
target_compile_features(irodori PRIVATE cxx_std_17)
target_include_directories(irodori PRIVATE
    "${CMAKE_CURRENT_SOURCE_DIR}/../common"
    "${AUDIOCPP_SOURCE_DIR}/external/utf8proc")
target_link_libraries(irodori PRIVATE engine_runtime utf8proc_vendor studio_httplib)
if(WIN32)
    target_link_libraries(irodori PRIVATE ws2_32)
    target_sources(irodori PRIVATE "${AUDIOCPP_SOURCE_DIR}/cmake/audiocpp_utf8.manifest")
    target_compile_options(irodori PRIVATE /W4)
    if(ENGINE_ENABLE_CUDA)
        find_package(CUDAToolkit REQUIRED)
        set(cuda_runtime_dirs "${CUDAToolkit_BIN_DIR}" "${CUDAToolkit_BIN_DIR}/x64")
        find_file(STUDIO_CUBLAS_DLL NAMES "cublas64_${CUDAToolkit_VERSION_MAJOR}.dll"
            HINTS ${cuda_runtime_dirs} NO_DEFAULT_PATH REQUIRED)
        find_file(STUDIO_CUBLAS_LT_DLL NAMES "cublasLt64_${CUDAToolkit_VERSION_MAJOR}.dll"
            HINTS ${cuda_runtime_dirs} NO_DEFAULT_PATH REQUIRED)
        set(cuda_runtime_dlls "${STUDIO_CUBLAS_DLL}" "${STUDIO_CUBLAS_LT_DLL}")
        add_custom_command(TARGET irodori POST_BUILD
            COMMAND "${CMAKE_COMMAND}" -E copy_if_different
                ${cuda_runtime_dlls} "$<TARGET_FILE_DIR:irodori>"
            VERBATIM)
        install(FILES ${cuda_runtime_dlls} DESTINATION .)
    endif()
endif()

install(TARGETS irodori RUNTIME DESTINATION .)
install(FILES params.json DESTINATION .)
