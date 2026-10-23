APP_NAME = BetterCmdTab
BUILD_DIR = build
APP_BUNDLE = $(BUILD_DIR)/$(APP_NAME).app
CONTENTS = $(APP_BUNDLE)/Contents
MACOS = $(CONTENTS)/MacOS
SRC_DIR = BetterCmdTab/BetterCmdTab
SOURCES = $(wildcard $(SRC_DIR)/*.swift)
SWIFT_FLAGS = -framework Cocoa -framework ApplicationServices -swift-version 5

# Sign with a stable identity so TCC permissions survive rebuilds (falls back to ad-hoc)
SIGN_IDENTITY ?= $(or $(shell security find-identity -v -p codesigning | awk '/Apple Development/ {print $$2; exit}'),-)

INSTALL_DIR = /Applications
INSTALLED_APP = $(INSTALL_DIR)/$(APP_NAME).app

.PHONY: all clean run install uninstall

all:
	@mkdir -p $(MACOS)
	swiftc -o $(MACOS)/$(APP_NAME) $(SOURCES) $(SWIFT_FLAGS)
	cp $(SRC_DIR)/Info.plist $(CONTENTS)/Info.plist
	codesign --force --sign "$(SIGN_IDENTITY)" --entitlements $(SRC_DIR)/BetterCmdTab.entitlements $(APP_BUNDLE)

clean:
	rm -rf $(BUILD_DIR)

install: all
	@echo "Installing to $(INSTALL_DIR)..."
	rm -rf $(INSTALLED_APP)
	cp -R $(APP_BUNDLE) $(INSTALLED_APP)
	@echo "Installed. Run: open $(INSTALLED_APP)"

uninstall:
	rm -rf $(INSTALLED_APP)
	rm -f ~/Library/LaunchAgents/com.yuji.BetterCmdTab.plist
	@echo "Uninstalled."

run: all
	open $(APP_BUNDLE)
