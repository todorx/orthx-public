cmake_minimum_required(VERSION 3.22.1)
project(readaloud LANGUAGES C CXX)

include("${CMAKE_CURRENT_LIST_DIR}/rhvoice.cmake")

add_library(readaloud SHARED
  read_aloud_jni.cpp
  synth.cpp)
target_link_libraries(readaloud PRIVATE rhvoice log)
set_target_properties(readaloud PROPERTIES CXX_STANDARD 17 CXX_STANDARD_REQUIRED ON)

# Android 15 devices page memory in 16 KB units, and Play requires libraries
# aligned for it from November 2025.
target_link_options(readaloud PRIVATE -Wl,-z,max-page-size=16384)
