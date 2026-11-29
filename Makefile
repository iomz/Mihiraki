APP      := build/Mihiraki.app
CONFIG   := release
ARCH     := arm64
BIN_DIR   = $(shell swift build -c $(CONFIG) --arch $(ARCH) --show-bin-path)
SPARKLE  := .build/artifacts/sparkle/Sparkle
# Command Line Tools keep the swift-testing macro plugin outside SwiftPM's default search path.
TEST_PLUGINS := $(firstword $(wildcard $(shell xcode-select -p)/usr/lib/swift/host/plugins/testing))

ICON_MASTER := Resources/Artwork/AppIcon.png
ICNS        := build/icons/AppIcon.icns
CATALOG     := build/icons/Assets.car
# actool (full Xcode only) builds the catalog that keeps Finder from boxing the icon in gray.
# Same lookup as Scripts/compile-icon-catalog.sh: active toolchain, else DEVELOPER_DIR or the default Xcode.
HAVE_ACTOOL := $(shell { xcrun --find actool || DEVELOPER_DIR="$${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}" xcrun --find actool; } >/dev/null 2>&1 && echo yes)

.PHONY: all app build test check dmg appcast pages run install clean

all: app

build:
	swift build -c $(CONFIG) --arch $(ARCH)

$(ICNS): $(ICON_MASTER) Scripts/generate-icon.swift
	rm -rf build/icons/AppIcon.iconset
	mkdir -p build/icons
	swift Scripts/generate-icon.swift $(ICON_MASTER) build/icons/AppIcon.iconset
	iconutil --convert icns --output $@ build/icons/AppIcon.iconset

$(CATALOG): Resources/AppIcon.icon/icon.json Resources/AppIcon.icon/Assets/AppIcon.png Scripts/compile-icon-catalog.sh
	Scripts/compile-icon-catalog.sh $@

app: build $(ICNS) $(if $(HAVE_ACTOOL),$(CATALOG))
	rm -rf $(APP)
	mkdir -p $(APP)/Contents/MacOS $(APP)/Contents/Resources $(APP)/Contents/Frameworks
	cp $(BIN_DIR)/Mihiraki $(APP)/Contents/MacOS/
	cp Resources/Info.plist $(APP)/Contents/
	cp $(ICNS) $(APP)/Contents/Resources/
	ditto $(SPARKLE)/Sparkle.xcframework/macos-arm64_x86_64/Sparkle.framework $(APP)/Contents/Frameworks/Sparkle.framework
	cp $(SPARKLE)/LICENSE $(APP)/Contents/Resources/Sparkle-LICENSE.txt
ifeq ($(HAVE_ACTOOL),yes)
	cp $(CATALOG) $(APP)/Contents/Resources/
	/usr/libexec/PlistBuddy -c 'Add :CFBundleIconName string AppIcon' $(APP)/Contents/Info.plist
else
	@echo "note: Xcode not found; shipping AppIcon.icns only (Finder on macOS 26+ may show it in a gray container)"
endif
	Scripts/sign-app.sh $(APP)
	@echo "Built $(APP)"

test:
	swift test $(if $(TEST_PLUGINS),-Xswiftc -plugin-path -Xswiftc $(TEST_PLUGINS))

# Release checks: About metadata, Sparkle preferences, and the built bundle.
check: app
	Scripts/test-about.sh
	Scripts/test-updater.sh
	Scripts/test-distribution.sh $(APP)

# Release steps (see DEVELOPMENT.md). Each refuses to overwrite earlier output.
dmg: check
	Scripts/package-dmg.sh $(APP)
	Scripts/test-dmg.sh

# PREVIOUS=path/to/published/appcast.xml keeps the earlier releases in the feed.
appcast:
	Scripts/generate-appcast.sh $(PREVIOUS)

pages:
	Scripts/prepare-pages.sh

run: app
	open $(APP)

install: app
	rm -rf /Applications/Mihiraki.app
	cp -R $(APP) /Applications/

clean:
	rm -rf .build build
