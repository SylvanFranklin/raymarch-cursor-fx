SOURCES := $(filter-out Sources/Launch.swift,$(wildcard Sources/*.swift))
TESTS := $(wildcard Tests/*.swift)
APP := Raymarch Cursor FX.app
ZIP := .build/Raymarch-Cursor-FX-$(shell cat VERSION).zip

.PHONY: build test test-herdr run artwork package

build:
	./build.sh

run: build
	open "$(APP)"

.build/check: $(SOURCES) $(TESTS)
	mkdir -p .build
	swiftc $(SOURCES) $(TESTS) -o $@

test: .build/check
	.build/check .build/gallery.png --gallery

# Opt in to a real window export. Use the same optimization as the installed app.
test-herdr:
	mkdir -p .build
	swiftc -O $(SOURCES) $(TESTS) -o .build/check-herdr
	.build/check-herdr --live-herdr --distort

artwork: test
	swiftc $(SOURCES) Tools/main.swift -o .build/artwork
	.build/artwork
	iconutil -c icns -o Resources/AppIcon.icns .build/AppIcon.iconset
	cp .build/gallery.png Gallery.png

package: test
	UNIVERSAL=1 ./build.sh
	cmp Resources/Whip.wav "$(APP)/Contents/Resources/Whip.wav"
	cmp Resources/AppIcon.icns "$(APP)/Contents/Resources/AppIcon.icns"
	rm -f "$(ZIP)"
	ditto -c -k --keepParent "$(APP)" "$(ZIP)"
	shasum -a 256 "$(ZIP)"
