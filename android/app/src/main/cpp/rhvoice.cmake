# The RHVoice speech engine, built from the sources vendored for iOS in
# ios/ThirdParty/RHVoice-spm (tool/vendor_rhvoice.sh). Defines the static
# library `rhvoice`, which exports the C API of RHVoice.h.
#
# Used by the Android build (CMakeLists.txt here) and, for checking the voice
# on a computer, by any host CMake project that includes this file.

get_filename_component(PRAVOSLAVEN_ROOT "${CMAKE_CURRENT_LIST_DIR}/../../../../.." ABSOLUTE)
set(RHVOICE_SPM "${PRAVOSLAVEN_ROOT}/ios/ThirdParty/RHVoice-spm")
set(RHVOICE_ROOT "${RHVOICE_SPM}/RHVoice/RHVoice")
set(RHVOICE_VERSION "1.18.3")

file(GLOB RHVOICE_CORE_SOURCES "${RHVOICE_ROOT}/src/core/*.cpp")
# unidata.cpp, emoji_data.cpp and userdict_parser.c are included by other
# files, not compiled on their own.
list(FILTER RHVOICE_CORE_SOURCES EXCLUDE REGEX "/(unidata|emoji_data)\\.cpp$")
file(GLOB RHVOICE_HTS_SOURCES "${RHVOICE_ROOT}/src/hts_engine/*.c")

# Boost is vendored as headers only, one include folder per library.
file(GLOB RHVOICE_BOOST_INCLUDES "${RHVOICE_ROOT}/external/libs/boost/libs/*/include")
list(APPEND RHVOICE_BOOST_INCLUDES
  "${RHVOICE_ROOT}/external/libs/boost/libs/mpl/preprocessed/include")

add_library(rhvoice STATIC
  ${RHVOICE_CORE_SOURCES}
  ${RHVOICE_HTS_SOURCES}
  "${RHVOICE_ROOT}/src/lib/lib.cpp")

target_include_directories(rhvoice
  PUBLIC "${RHVOICE_ROOT}/src/include"
  PRIVATE
    "${RHVOICE_ROOT}/src/hts_engine"
    "${RHVOICE_ROOT}/src/third-party/utf8"
    "${RHVOICE_ROOT}/src/third-party/rapidxml"
    "${RHVOICE_SPM}/Sources/Mock"
    ${RHVOICE_BOOST_INCLUDES})

# ANDROID keeps the engine from including a generated config.h. The data and
# config paths are empty: the caller gives them when the engine starts.
target_compile_definitions(rhvoice PRIVATE
  ANDROID
  RHVOICE
  "PACKAGE=\"RHVoice\""
  "VERSION=\"${RHVOICE_VERSION}\""
  "DATA_PATH=\"\""
  "CONFIG_PATH=\"\""
  ENABLE_SONIC=0)

# C++14: the engine uses std::unary_function and std::binary_function, which
# libc++ drops from C++17 on.
set_target_properties(rhvoice PROPERTIES
  CXX_STANDARD 14
  CXX_STANDARD_REQUIRED ON
  POSITION_INDEPENDENT_CODE ON)

# The vendored engine is not ours to tidy.
target_compile_options(rhvoice PRIVATE -w)
