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

if(WIN32)
    target_compile_definitions(driver_vrreceiver PRIVATE WIN32_LEAN_AND_MEAN NOMINMAX)
    target_link_libraries(driver_vrreceiver PRIVATE ws2_32)
    install(TARGETS driver_vrreceiver RUNTIME DESTINATION vrreceiver/bin/win64)
else()
    find_package(Threads REQUIRED)
    target_link_libraries(driver_vrreceiver PRIVATE Threads::Threads)
    # que no dependa de la libstdc++ de tu sistema: SteamVR corre con su propio runtime
    target_link_options(driver_vrreceiver PRIVATE -static-libstdc++ -static-libgcc -Wl,--exclude-libs,ALL)
    # solo HmdDriverFactory debe ser visible, para no pisar simbolos del runtime de SteamVR
    target_compile_options(driver_vrreceiver PRIVATE -fvisibility=hidden -fvisibility-inlines-hidden)
    set_target_properties(driver_vrreceiver PROPERTIES PREFIX "")   # driver_vrreceiver.so, no libdriver_...
    install(TARGETS driver_vrreceiver LIBRARY DESTINATION vrreceiver/bin/linux64)
endif()

install(DIRECTORY package/ DESTINATION vrreceiver)
