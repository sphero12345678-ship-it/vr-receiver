cmake_minimum_required(VERSION 3.20)
project(vrreceiver_driver CXX)
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_MSVC_RUNTIME_LIBRARY "MultiThreaded")   # sin depender del redistribuible de VC++

include(FetchContent)
FetchContent_Declare(openvr
    GIT_REPOSITORY https://github.com/ValveSoftware/openvr.git
    GIT_TAG v2.2.3
    GIT_SHALLOW TRUE
    SOURCE_SUBDIR no_build)      # solo queremos los headers, no compilar el SDK
FetchContent_MakeAvailable(openvr)

add_library(driver_vrreceiver SHARED src/driver.cpp)
target_include_directories(driver_vrreceiver PRIVATE ${openvr_SOURCE_DIR}/headers)
target_compile_definitions(driver_vrreceiver PRIVATE WIN32_LEAN_AND_MEAN NOMINMAX)
target_link_libraries(driver_vrreceiver PRIVATE ws2_32)

install(TARGETS driver_vrreceiver RUNTIME DESTINATION vrreceiver/bin/win64)
install(DIRECTORY package/ DESTINATION vrreceiver)
