cmake_minimum_required(VERSION 3.16)
project(hello VERSION 1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# Put executables in build/bin on every platform.
# The empty generator expression stops multi-config generators (Visual Studio, Xcode)
# from adding a Release/ or Debug/ subdirectory.
set(CMAKE_RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin$<0:>")

add_library(calc STATIC src/calc.cpp)
target_include_directories(calc PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}/src")

add_executable(hello src/main.cpp)
target_link_libraries(hello PRIVATE calc)

option(HELLO_BUILD_TESTS "Build unit tests" ON)

if(HELLO_BUILD_TESTS)
  enable_testing()

  include(FetchContent)
  FetchContent_Declare(
    googletest
    URL https://github.com/google/googletest/archive/refs/tags/v1.15.2.zip
    # FALSE: extracted files get the current time. TRUE fails on exFAT/FAT drives
    # with "Can't restore time" and also breaks rebuilds when the URL changes.
    DOWNLOAD_EXTRACT_TIMESTAMP FALSE
  )
  # Use the same C runtime as the project on Windows (MSVC).
  set(gtest_force_shared_crt ON CACHE BOOL "" FORCE)
  set(INSTALL_GTEST OFF CACHE BOOL "" FORCE)
  FetchContent_MakeAvailable(googletest)

  add_executable(unit_tests tests/test_calc.cpp)
  target_link_libraries(unit_tests PRIVATE calc GTest::gtest_main)

  include(GoogleTest)
  gtest_discover_tests(unit_tests)

  # Smoke test: the hello executable runs and prints the greeting.
  add_test(NAME HelloRuns COMMAND hello)
  set_tests_properties(HelloRuns PROPERTIES PASS_REGULAR_EXPRESSION "Hello, World!")
endif()
