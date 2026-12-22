cmake_minimum_required(VERSION 3.18)
project(avs_python_validation C)
# Release adapters must pass the app-owned target CPython SDK, not discover a system interpreter.
find_package(Python3 REQUIRED COMPONENTS Development.Embed)
add_library(avs_python_validation SHARED bridge.c)
target_link_libraries(avs_python_validation PRIVATE Python3::Python)
