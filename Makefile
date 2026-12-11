APP := dist/Mac-Mic-Mute-AirPods.app
DEST ?= /Applications

.PHONY: build test run install uninstall dmg icon clean

build:
	./build.sh

dmg:
	./scripts/package.sh

icon:
	swift scripts/make-icon.swift

test:
	swift test

run: build
	open "$(APP)"

install: build
	ditto "$(APP)" "$(DEST)/Mac-Mic-Mute-AirPods.app"
	@echo "Installed to $(DEST)/Mac-Mic-Mute-AirPods.app"

uninstall:
	rm -rf "$(DEST)/Mac-Mic-Mute-AirPods.app"

clean:
	rm -rf .build dist
