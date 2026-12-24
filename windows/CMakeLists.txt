# Windows (desktop): compile хийх native код байхгүй. openim-sdk-core-оос build хийсэн DLL-ийг
# (`scripts/build_windows.ps1` эсвэл `make flutter-windows`) аппын exe-ийн хажууд багцална;
# Dart тал нь FFI-аар дуудна (lib/src/ffi/ffi_method_channel.dart).
cmake_minimum_required(VERSION 3.14)

set(PROJECT_NAME "flutter_openim_sdk")
project(${PROJECT_NAME} LANGUAGES CXX)

set(OPENIM_SDK_DLL "${CMAKE_CURRENT_SOURCE_DIR}/libs/openim_sdk_ffi.dll")
if(NOT EXISTS "${OPENIM_SDK_DLL}")
  message(FATAL_ERROR "${OPENIM_SDK_DLL} not found. Build it from openim-sdk-core: scripts/build_windows.ps1")
endif()

set(flutter_openim_sdk_bundled_libraries "${OPENIM_SDK_DLL}" PARENT_SCOPE)
