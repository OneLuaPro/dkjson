# ------------------------------------------------------------------------------
# CMake for dkjson
# ------------------------------------------------------------------------------
# Setup with Visual Studio 17 2022 generator for x64
# ------------------------------------------------------------------------------
# Visual Studio is a mutlti-configuration generator
# https://stackoverflow.com/questions/24460486/
#
# Basic instructions for out-of-source build
# ------------------------------------------
# mkdir build && cd build
# cmake .. -G "Visual Studio 17 2022" -A x64
# cmake --build . --config Release
# cmake --install . --config Release
# 
# Available architectures (-A ...) are: Win32, x64, ARM, ARM64
#
# Note: As dkjson does not comprise any files to be compiled and linked (just
# the documentation to be created and files to be installed properly) the
# mention of architecture or config is somewhat arbitrary.

# ------------------------------------------------------------------------------
# General definitions
cmake_minimum_required(VERSION 3.23 FATAL_ERROR)

# ------------------------------------------------------------------------------
# find liblua installation and version info
if(NOT LUA_HINTS)
  if(WIN32)
    set(LUA_HINTS "c:/Apps")
  endif()
endif()
find_package(liblua REQUIRED HINTS ${LUA_HINTS})
if(liblua_FOUND)
  message(STATUS "liblua version        : ${liblua_VERSION}")
  message(STATUS "liblua install prefix : ${LIBLUA_INSTALLDIR}")
  message(STATUS "liblua include dir    : ${LIBLUA_INCLUDEDIR}")
  message(STATUS "liblua lib dir        : ${LIBLUA_LIBDIR}")
else()
  message(FATAL_ERROR "Unable to find liblua version ${liblua_VERSION}.")
endif()
# Note: liblua_VERSION is set by find_package() directly. LIBLUA_INSTALLDIR,
# LIBLUA_INCLUDEDIR and LIBLUA_LIBDIR are set by libluaConfigVersion.cmake in
# <prefix>/share/cmake/liblua.

# ------------------------------------------------------------------------------
# Installation prefix directory - automatically set from find_package()
# Needs to be defined before project definition statement - for whatever reason
if(NOT CMAKE_INSTALL_PREFIX)
  set(CMAKE_INSTALL_PREFIX ${LIBLUA_INSTALLDIR})
endif()

# ------------------------------------------------------------------------------
# Project defintion
project(dkjson C)

# ------------------------------------------------------------------------------
# Other settings
set(CMAKE_VERBOSE_MAKEFILE OFF)

# ------------------------------------------------------------------------------
# Setup GNU-alike installatin directories
include (GNUInstallDirs)
set(INSTALL_BINDIR
  ${CMAKE_INSTALL_BINDIR} CACHE PATH "Installation directory for executables")
set(INSTALL_DOCDIR
  ${CMAKE_INSTALL_DOCDIR} CACHE PATH "Installation directory for documentation")
set(INSTALL_DATAROOTDIR
  ${CMAKE_INSTALL_DATAROOTDIR} CACHE PATH "Installation directory for data")
# Lua-specific installation dirs
set(INSTALL_TOP_LDIR
  ${INSTALL_DATAROOTDIR}/lua/${liblua_VERSION_MAJOR}.${liblua_VERSION_MINOR})

# ------------------------------------------------------------------------------
# Version in the documentation, taken from the module
file(STRINGS src/dkjson.lua DKJSON_VERSION REGEX "^local json = { version = ")
string(REGEX MATCH "[0-9]+(\\.[0-9]+)+" DKJSON_VERSION "${DKJSON_VERSION}")
if(NOT DKJSON_VERSION)
  message(FATAL_ERROR "No version number found in src/dkjson.lua.")
endif()
message(STATUS "dkjson version        : ${DKJSON_VERSION}")

# ------------------------------------------------------------------------------
# Install dkjson
install(FILES src/dkjson.lua DESTINATION ${INSTALL_TOP_LDIR})

# ------------------------------------------------------------------------------
# Documentation (Pandoc)
# dkjson.html = doc/dkjson.md.in + sections of doc/readme.md, the documentation
# of the original. The filter doc/dkjson.lua joins them and compares them with
# src/dkjson.lua.
find_program(PANDOC_EXECUTABLE pandoc DOC "Path to pandoc executable")
if(NOT PANDOC_EXECUTABLE)
  if(WIN32)
    message(FATAL_ERROR "Pandoc not found, it is needed to create dkjson.html.")
  endif()
  message(STATUS "Pandoc not found, dkjson.html is not created.")
  return()
endif()
set(DOC_SOURCE "${PROJECT_BINARY_DIR}/dkjson.md")
configure_file(doc/dkjson.md.in "${DOC_SOURCE}" @ONLY)
set(DOC_HTML "${PROJECT_BINARY_DIR}/dkjson.html")
add_custom_command(
  OUTPUT "${DOC_HTML}"
  COMMAND ${PANDOC_EXECUTABLE} "${DOC_SOURCE}"
  -f gfm -t html5 -s --metadata title=dkjson --metadata lang=en
  --metadata readme=doc/readme.md --metadata source=src/dkjson.lua
  --metadata version=${DKJSON_VERSION}
  --lua-filter doc/dkjson.lua --toc --toc-depth=2
  --embed-resources --css doc/dkjson.css -o "${DOC_HTML}"
  DEPENDS "${DOC_SOURCE}" doc/readme.md src/dkjson.lua
  doc/dkjson.lua doc/dkjson.css
  WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}"
  COMMENT "Converting dkjson.md to dkjson.html"
  VERBATIM
)
add_custom_target(dkjson_doc ALL DEPENDS "${DOC_HTML}")
install(FILES "${DOC_HTML}" DESTINATION ${INSTALL_DOCDIR})
