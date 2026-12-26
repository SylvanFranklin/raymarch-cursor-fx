SOURCES := $(filter-out Sources/Launch.swift,$(wildcard Sources/*.swift))
TESTS := $(wildcard Tests/*.swift)
BLOOD ?= blood
CORE := package.blood $(wildcard Core/*.blood)
ARCH := $(shell uname -m)
CHECK := Tools/compile.sh $(ARCH) '@executable_path/blood/$(ARCH)'
APP := Raymarch Cursor FX.app
ZIP := .build/Raymarch-Cursor-FX-$(shell cat VERSION).zip

.PHONY: build test test-herdr run artwork package

build:
	./build.sh

run: build
	open "$(APP)"

.build/check: $(SOURCES) $(TESTS) $(CORE) Tools/compile.sh Makefile
	$(CHECK) $(SOURCES) $(TESTS) -o $@

test: .build/check
	$(BLOOD) test
	.build/check .build/gallery.png --gallery

# Opt in to a real window export. Use the same optimization as the installed app.
test-herdr:
	$(CHECK) -O $(SOURCES) $(TESTS) -o .build/check-herdr
	.build/check-herdr --live-herdr --distort

artwork: test
	sh Tools/icon.sh
	cp .build/gallery.png Gallery.png

package: test
	UNIVERSAL=1 ./build.sh
	cmp Resources/Whip.wav "$(APP)/Contents/Resources/Whip.wav"
	cmp Resources/AppIcon.icns "$(APP)/Contents/Resources/AppIcon.icns"
	rm -f "$(ZIP)"
	ditto -c -k --keepParent "$(APP)" "$(ZIP)"
	shasum -a 256 "$(ZIP)"
