SOURCES := $(filter-out Sources/Launch.swift,$(wildcard Sources/*.swift))
TESTS := $(wildcard Tests/*.swift)
BLOOD ?= blood
CORE := package.blood $(wildcard Core/*.blood)
ARCH := $(shell uname -m)
CHECK := Tools/compile.sh $(ARCH) .build/blood/$(ARCH) '@executable_path/blood/$(ARCH)'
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

test: .build/check .build/check-flock
	$(BLOOD) test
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
	rm -f "$(ZIP)"
	ditto -c -k --keepParent "$(APP)" "$(ZIP)"
	shasum -a 256 "$(ZIP)"
