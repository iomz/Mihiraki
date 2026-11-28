APP      := build/Mihiraki.app
CONFIG   := release
BIN_DIR   = $(shell swift build -c $(CONFIG) --show-bin-path)
# Command Line Tools keep the swift-testing macro plugin outside SwiftPM's default search path.
TEST_PLUGINS := $(firstword $(wildcard $(shell xcode-select -p)/usr/lib/swift/host/plugins/testing))

ICON_MASTER := Resources/Artwork/AppIcon.png
ICNS        := build/icons/AppIcon.icns
CATALOG     := build/icons/Assets.car
# actool (full Xcode only) builds the catalog that keeps Finder from boxing the icon in gray.
# Same lookup as Scripts/compile-icon-catalog.sh: active toolchain, else DEVELOPER_DIR or the default Xcode.
HAVE_ACTOOL := $(shell { xcrun --find actool || DEVELOPER_DIR="$${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}" xcrun --find actool; } >/dev/null 2>&1 && echo yes)

.PHONY: all app build test run install clean

all: app

build:
	swift build -c $(CONFIG)

$(ICNS): $(ICON_MASTER) Scripts/generate-icon.swift
	rm -rf build/icons/AppIcon.iconset
	mkdir -p build/icons
	swift Scripts/generate-icon.swift $(ICON_MASTER) build/icons/AppIcon.iconset
	iconutil --convert icns --output $@ build/icons/AppIcon.iconset

$(CATALOG): Resources/AppIcon.icon/icon.json Resources/AppIcon.icon/Assets/AppIcon.png Scripts/compile-icon-catalog.sh
	Scripts/compile-icon-catalog.sh $@

app: build $(ICNS) $(if $(HAVE_ACTOOL),$(CATALOG))
	rm -rf $(APP)
	mkdir -p $(APP)/Contents/MacOS $(APP)/Contents/Resources
	cp $(BIN_DIR)/Mihiraki $(APP)/Contents/MacOS/
	cp Resources/Info.plist $(APP)/Contents/
	cp $(ICNS) $(APP)/Contents/Resources/
ifeq ($(HAVE_ACTOOL),yes)
	cp $(CATALOG) $(APP)/Contents/Resources/
	/usr/libexec/PlistBuddy -c 'Add :CFBundleIconName string AppIcon' $(APP)/Contents/Info.plist
else
	@echo "note: Xcode not found; shipping AppIcon.icns only (Finder on macOS 26+ may show it in a gray container)"
endif
	codesign --force --sign - $(APP)
	@echo "Built $(APP)"

test:
	swift test $(if $(TEST_PLUGINS),-Xswiftc -plugin-path -Xswiftc $(TEST_PLUGINS))

run: app
	open $(APP)

install: app
	rm -rf /Applications/Mihiraki.app
	cp -R $(APP) /Applications/

clean:
	rm -rf .build build
