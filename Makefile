SOURCES := $(filter-out Sources/Launch.swift,$(wildcard Sources/*.swift))
TESTS := $(wildcard Tests/*.swift)
BLOOD ?= blood
CORE := package.blood $(wildcard Core/*.blood)
ARCH := $(shell uname -m)
LIBDIR := .build/blood/$(ARCH)
CHECK := Tools/compile.sh $(ARCH) $(LIBDIR) '@executable_path/blood/$(ARCH)'
APP := Raymarch Cursor FX.app
ZIP := .build/Raymarch-Cursor-FX-$(shell cat VERSION).zip

.PHONY: build core test test-herdr run artwork package compare

build:
	./build.sh

core:
	Tools/core.sh $(if $(filter 1,$(UNIVERSAL)),universal,$(ARCH))

run: build
	open "$(APP)"

.build/check: $(SOURCES) $(TESTS) $(CORE) Tools/compile.sh Tools/core.sh Makefile | core
	$(CHECK) $(SOURCES) $(TESTS) -o $@

# Only these two Swift files are needed by another flock host.
.build/check-flock: .build/check Tests/FlockHost/main.swift
	$(CHECK) -O Sources/Blood.swift Sources/Flock.swift Tests/FlockHost/main.swift -o $@

.build/check-bridge: .build/check Tests/Bridge.c
	$(CC) -std=c11 -Wall -Wextra -Werror -target $(ARCH)-apple-macosx14.0 -I $(LIBDIR) \
	  -L $(LIBDIR) -lCursorFX -Wl,-rpath,@executable_path/blood/$(ARCH) Tests/Bridge.c -o $@

test: .build/check .build/check-flock .build/check-bridge
	"$(BLOOD)" test
	.build/check-bridge
	.build/check-flock
	.build/check .build/gallery.png --gallery
	.build/check .build/scenes --scenes

compare: .build/check
	Tools/compare.sh

# Opt in to a real window export. Use the same optimization as the installed app.
test-herdr: core
	$(CHECK) -O $(SOURCES) $(TESTS) -o .build/check-herdr
	.build/check-herdr --live-herdr --distort

artwork: test
	sh Tools/icon.sh
	cp .build/gallery.png Gallery.png

package: test
	CURSOR_FX_CORE= UNIVERSAL=1 ./build.sh
	cmp Resources/Whip.wav "$(APP)/Contents/Resources/Whip.wav"
	cmp Resources/AppIcon.icns "$(APP)/Contents/Resources/AppIcon.icns"
	cmp Resources/Blood-LICENSE.txt "$(APP)/Contents/Resources/Blood-LICENSE.txt"
	rm -f "$(ZIP)"
	ditto -c -k --keepParent "$(APP)" "$(ZIP)"
	Tools/verify-package.sh "$(APP)" "$(ZIP)" $(SOURCES) $(TESTS)
	shasum -a 256 "$(ZIP)"
