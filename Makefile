#**************************************************************************************************
#
#   raylib makefile for Desktop platforms, Raspberry Pi, Android and HTML5
#
#   Copyright (c) 2013-2019 Ramon Santamaria (@raysan5)
#
#   This software is provided "as-is", without any express or implied warranty. In no event
#   will the authors be held liable for any damages arising from the use of this software.
#
#   Permission is granted to anyone to use this software for any purpose, including commercial
#   applications, and to alter it and redistribute it freely, subject to the following restrictions:
#
#     1. The origin of this software must not be misrepresented; you must not claim that you
#     wrote the original software. If you use this software in a product, an acknowledgment
#     in the product documentation would be appreciated but is not required.
#
#     2. Altered source versions must be plainly marked as such, and must not be misrepresented
#     as being the original software.
#
#     3. This notice may not be removed or altered from any source distribution.
#
#**************************************************************************************************
#
#   ALTERED VERSION: trimmed down for this starter template (desktop only: Windows, Linux,
#   macOS, BSD). The original raylib Makefile also covers Raspberry Pi, Android and HTML5.
#
#**************************************************************************************************

.PHONY: all clean

# ---- Project settings ---------------------------------------------------------------------------

PROJECT_NAME        ?= game
RAYLIB_VERSION      ?= 6.2.0

# Build mode: DEBUG or RELEASE
BUILD_MODE          ?= RELEASE

# Only desktop builds are supported by this template
PLATFORM            ?= PLATFORM_DESKTOP

# Windows: where raylib and the w64devkit compiler are installed (raylib installer defaults)
RAYLIB_PATH         ?= C:/raylib/raylib
COMPILER_PATH       ?= C:/raylib/w64devkit/bin

# Linux / macOS / BSD: where raylib was installed (e.g. Homebrew, or `sudo make install`)
DESTDIR             ?= /usr/local
RAYLIB_INSTALL_PATH ?= $(DESTDIR)/lib
RAYLIB_H_INSTALL_PATH ?= $(DESTDIR)/include

# Linux: link raylib as STATIC (.a) or SHARED (.so)
RAYLIB_LIBTYPE      ?= STATIC
# Linux: where the shared libraylib.so is found at runtime (RAYLIB_LIBTYPE=SHARED only)
EXAMPLE_RUNTIME_PATH ?= $(RAYLIB_INSTALL_PATH)
# Linux: set to TRUE when running under Wayland instead of X11
USE_WAYLAND_DISPLAY ?= FALSE

# ---- Detect the operating system ----------------------------------------------------------------

ifeq ($(OS),Windows_NT)
    PLATFORM_OS = WINDOWS
    EXT = .exe
    export PATH := $(COMPILER_PATH):$(PATH)
    # Use the POSIX shell that ships with w64devkit so mkdir -p / rm -rf work
    ifneq ($(wildcard $(COMPILER_PATH)/sh.exe),)
        SHELL := $(COMPILER_PATH)/sh.exe
    endif
else
    UNAMEOS := $(shell uname)
    ifeq ($(UNAMEOS),Linux)
        PLATFORM_OS = LINUX
    else ifeq ($(UNAMEOS),Darwin)
        PLATFORM_OS = OSX
    else
        # FreeBSD, OpenBSD, NetBSD, DragonFly
        PLATFORM_OS = BSD
    endif
endif

# ---- Compiler and flags -------------------------------------------------------------------------

CC = g++
ifneq ($(filter OSX BSD,$(PLATFORM_OS)),)
    CC = clang++
endif

#  -std=c++17           C++ language standard
#  -Wall -Wextra        turn on most useful compiler warnings
#  -Wno-missing-braces  ignore a noisy warning for raylib's struct initializers
#  -MMD -MP             write .d files, so editing a header rebuilds the .cpp files that use it
CFLAGS += -std=c++17 -Wall -Wextra -Wno-missing-braces -MMD -MP

ifeq ($(BUILD_MODE),DEBUG)
    CFLAGS += -g -O0
else
    CFLAGS += -O2
endif

# Header search paths
INCLUDE_PATHS = -I.
ifeq ($(PLATFORM_OS),WINDOWS)
    INCLUDE_PATHS += -I$(RAYLIB_PATH)/src -I$(RAYLIB_PATH)/src/external
else
    INCLUDE_PATHS += -I$(RAYLIB_H_INSTALL_PATH)
endif
ifneq ($(wildcard /opt/homebrew/include/.*),)
    INCLUDE_PATHS += -I/opt/homebrew/include
endif

# Library search paths and link-only flags
LDFLAGS = -L.
ifeq ($(PLATFORM_OS),WINDOWS)
    LDFLAGS += -L$(RAYLIB_PATH)/src
else
    LDFLAGS += -L$(RAYLIB_INSTALL_PATH)
endif
ifneq ($(wildcard /opt/homebrew/lib/.*),)
    LDFLAGS += -L/opt/homebrew/lib
endif

ifneq ($(BUILD_MODE),DEBUG)
    # Strip symbols from release builds
    LDFLAGS += -s
endif

ifeq ($(PLATFORM_OS),WINDOWS)
    # Resource file containing the Windows executable icon and properties
    LDFLAGS += $(RAYLIB_PATH)/src/raylib.rc.data
    # Link the C/C++ runtime statically, so the .exe runs without extra DLLs
    LDFLAGS += -static
    ifneq ($(BUILD_MODE),DEBUG)
        # Release builds are GUI apps: no console window
        # (debug builds keep the console so TraceLog/printf output is visible)
        LDFLAGS += -mwindows
    endif
endif
ifeq ($(PLATFORM_OS),LINUX)
    ifeq ($(RAYLIB_LIBTYPE),SHARED)
        # Tell the executable where to find libraylib.so at runtime
        LDFLAGS += -Wl,-rpath,$(EXAMPLE_RUNTIME_PATH)
    endif
endif

# Libraries to link
ifeq ($(PLATFORM_OS),WINDOWS)
    # WinMM is required for the high-resolution timer
    LDLIBS = -lraylib -lopengl32 -lgdi32 -lwinmm
endif
ifeq ($(PLATFORM_OS),LINUX)
    LDLIBS = -lraylib -lGL -lm -lpthread -ldl -lrt -lX11
    ifeq ($(USE_WAYLAND_DISPLAY),TRUE)
        LDLIBS += -lwayland-client -lwayland-cursor -lwayland-egl -lxkbcommon
    endif
endif
ifeq ($(PLATFORM_OS),OSX)
    LDLIBS = -lraylib -framework OpenGL -framework Cocoa -framework IOKit -framework CoreAudio -framework CoreVideo
endif
ifeq ($(PLATFORM_OS),BSD)
    LDLIBS = -lraylib -lGL -lpthread -lm -lX11 -lXrandr -lXinerama -lXi -lXxf86vm -lXcursor
endif

# ---- Sources and targets ------------------------------------------------------------------------

# Recursive wildcard: finds files in a folder and all its subfolders
rwildcard=$(foreach d,$(wildcard $1*),$(call rwildcard,$d/,$2) $(filter $(subst *,%,$2),$d))

# Every .cpp file under src/ (including subfolders) is compiled to its own object file.
# Debug and release objects live in separate folders, so switching modes does not mix flags.
SRC_DIR = src
OBJ_DIR = obj/$(BUILD_MODE)
SRCS = $(call rwildcard,$(SRC_DIR)/,*.cpp)
OBJS = $(patsubst $(SRC_DIR)/%.cpp,$(OBJ_DIR)/%.o,$(SRCS))
DEPS = $(OBJS:.o=.d)

TARGET = $(PROJECT_NAME)$(EXT)

# Marker file that changes whenever BUILD_MODE changes, forcing a relink,
# so the executable always matches the mode that was asked for
MODE_STAMP = obj/.build_mode_$(BUILD_MODE)

# Default target entry
all: $(TARGET)

# Link: only re-runs when an object file changed or the build mode switched
$(TARGET): $(OBJS) $(MODE_STAMP)
	$(CC) -o $@ $(OBJS) $(CFLAGS) $(LDFLAGS) $(LDLIBS)

# Compile: only re-runs for .cpp files that changed (or whose headers changed)
$(OBJ_DIR)/%.o: $(SRC_DIR)/%.cpp
	@mkdir -p $(@D)
	$(CC) -c $< -o $@ $(CFLAGS) $(INCLUDE_PATHS) -D$(PLATFORM)

$(MODE_STAMP):
	@mkdir -p obj
	@rm -f obj/.build_mode_*
	@touch $@

-include $(DEPS)

# Clean everything
clean:
	rm -rf obj $(TARGET)
	@echo Cleaning done
