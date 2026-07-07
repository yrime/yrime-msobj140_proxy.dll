cmake_minimum_required(VERSION 3.10)
project(msobj140_proxy)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# Build the proxy DLL
# Uses forwarder exports from .def file + import library from msobj140.dll
add_library(${PROJECT_NAME} SHARED
    src/dllmain.cpp
)

target_include_directories(${PROJECT_NAME} PRIVATE src)

# Set output name
set_target_properties(${PROJECT_NAME} PROPERTIES
    OUTPUT_NAME "msobj140_proxy"
    PREFIX ""
    SUFFIX ".dll"
)

# Link against msobj140.lib (generated from msobj140.dll)
set(MSOBJ140_LIB "${CMAKE_SOURCE_DIR}/src/msobj140.lib")
if(EXISTS ${MSOBJ140_LIB})
    target_link_libraries(${PROJECT_NAME} PRIVATE ${MSOBJ140_LIB})
    message(STATUS "Using import library: ${MSOBJ140_LIB}")
else()
    message(WARNING "msobj140.lib not found at ${MSOBJ140_LIB}")
    message(WARNING "Run: powershell -ExecutionPolicy Bypass -File scripts/generate_proxy.ps1")
    message(WARNING "Then copy generated/msobj140.lib to src/")
endif()

# Use .def file with forwarder exports
set(PROXY_DEF "${CMAKE_SOURCE_DIR}/src/msobj140_proxy.def")
if(EXISTS ${PROXY_DEF})
    target_sources(${PROJECT_NAME} PRIVATE ${PROXY_DEF})
    message(STATUS "Using forwarder exports: ${PROXY_DEF}")
endif()

# Custom target to regenerate proxy files
add_custom_target(regenerate
    COMMAND powershell -ExecutionPolicy Bypass -File "${CMAKE_SOURCE_DIR}/scripts/generate_proxy.ps1"
    WORKING_DIRECTORY ${CMAKE_SOURCE_DIR}
    COMMENT "Regenerating forwarder exports from msobj140.dll"
)

# Post-build message
add_custom_command(
    TARGET ${PROJECT_NAME} POST_BUILD
    COMMAND ${CMAKE_COMMAND} -E echo ""
    COMMAND ${CMAKE_COMMAND} -E echo "============================================"
    COMMAND ${CMAKE_COMMAND} -E echo "  Proxy DLL built: msobj140_proxy.dll"
    COMMAND ${CMAKE_COMMAND} -E echo "  Place msobj140.dll next to it at runtime."
    COMMAND ${CMAKE_COMMAND} -E echo "============================================"
    COMMAND ${CMAKE_COMMAND} -E echo ""
    COMMENT "Build complete"
)