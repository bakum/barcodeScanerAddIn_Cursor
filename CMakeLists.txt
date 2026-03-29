cmake_minimum_required(VERSION 3.20)

set(BARCODESCANERADDIN_VERSION "8.0.14.1")
project(barcodeScanerAddIn VERSION ${BARCODESCANERADDIN_VERSION} LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

# Keep local defaults from the existing Visual Studio project.
set(_BOOST_ROOT_DEFAULT "E:/boost/boost_1_84_0")
if(NOT DEFINED BOOST_ROOT OR BOOST_ROOT STREQUAL "")
  set(BOOST_ROOT "${_BOOST_ROOT_DEFAULT}" CACHE PATH "Boost root")
endif()
if(NOT EXISTS "${BOOST_ROOT}/boost/version.hpp" AND EXISTS "${_BOOST_ROOT_DEFAULT}/boost/version.hpp")
  set(BOOST_ROOT "${_BOOST_ROOT_DEFAULT}" CACHE PATH "Boost root" FORCE)
  message(STATUS "BOOST_ROOT invalid in cache; reset to ${_BOOST_ROOT_DEFAULT}")
endif()
if(NOT EXISTS "${BOOST_ROOT}/boost/version.hpp")
  message(FATAL_ERROR
    "Boost headers not found at BOOST_ROOT='${BOOST_ROOT}'.\n"
    "Reconfigure with: cmake -DBOOST_ROOT=<path-to-boost>")
endif()

if(WIN32)
  if(CMAKE_SIZEOF_VOID_P EQUAL 8)
    set(_addin_output_name "barcodeScanerAddInWin64")
  else()
    set(_addin_output_name "barcodeScanerAddInWin32")
  endif()
  set(BARCODESCANERADDIN_LIBRARY_NAME "${_addin_output_name}")
  configure_file(
    "${CMAKE_CURRENT_SOURCE_DIR}/addin.def.in"
    "${CMAKE_CURRENT_BINARY_DIR}/addin.def"
    @ONLY
  )
else()
  if(CMAKE_SIZEOF_VOID_P EQUAL 8)
    set(_addin_output_name "barcodeScanerAddInLin64")
  else()
    set(_addin_output_name "barcodeScanerAddInLin32")
  endif()
endif()

set(BARCODESCANERADDIN_SOURCES
  "${CMAKE_CURRENT_SOURCE_DIR}/src/Component.cpp"
  "${CMAKE_CURRENT_SOURCE_DIR}/src/Barcode.cpp"
  "${CMAKE_CURRENT_SOURCE_DIR}/src/serialstream.cpp"
  "${CMAKE_CURRENT_SOURCE_DIR}/src/TimeoutSerial.cpp"
  "${CMAKE_CURRENT_SOURCE_DIR}/src/exports.cpp"
  "${CMAKE_CURRENT_SOURCE_DIR}/src/dllmain.cpp"
)

if(WIN32)
  list(APPEND BARCODESCANERADDIN_SOURCES "${CMAKE_CURRENT_BINARY_DIR}/addin.def")
endif()

add_library(barcodeScanerAddIn SHARED ${BARCODESCANERADDIN_SOURCES})

target_include_directories(barcodeScanerAddIn PRIVATE
  "${CMAKE_CURRENT_SOURCE_DIR}/include"
  "${CMAKE_CURRENT_SOURCE_DIR}/src"
  "${BOOST_ROOT}"
  "${BOOST_ROOT}/stage/lib"
)

target_compile_definitions(barcodeScanerAddIn PRIVATE
  BARCODESCANERADDIN_EXPORTS
  BARCODESCANERADDIN_VERSION="${BARCODESCANERADDIN_VERSION}"
)

if(WIN32)
  target_compile_definitions(barcodeScanerAddIn PRIVATE
    _WINDOWS
    _USRDLL
    _CRT_SECURE_NO_WARNINGS
    _WIN32_WINNT=0x0601
    UNICODE
    _UNICODE
  )
  if(CMAKE_SIZEOF_VOID_P EQUAL 4)
    target_compile_definitions(barcodeScanerAddIn PRIVATE WIN32)
  endif()
endif()

set_target_properties(barcodeScanerAddIn PROPERTIES
  OUTPUT_NAME "${_addin_output_name}"
  PREFIX ""
)

if(WIN32)
  set_target_properties(barcodeScanerAddIn PROPERTIES WINDOWS_EXPORT_ALL_SYMBOLS OFF)
  target_link_directories(barcodeScanerAddIn PRIVATE
    "${BOOST_ROOT}/stage/lib"
  )
endif()

if(MSVC)
  target_compile_options(barcodeScanerAddIn PRIVATE /W3 /permissive- /utf-8)
elseif(CMAKE_CXX_COMPILER_ID MATCHES "GNU|Clang")
  target_compile_options(barcodeScanerAddIn PRIVATE -Wall -Wextra -finput-charset=UTF-8 -fexec-charset=UTF-8)
endif()
