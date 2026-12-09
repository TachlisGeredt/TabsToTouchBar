APP_NAME := TabsToTouchBar
BUILD_DIR := build
APP_BUNDLE := $(BUILD_DIR)/$(APP_NAME).app
INSTALL_DIR ?= /Applications

.PHONY: all build test install uninstall clean

all: build

build:
	./scripts/build_app.sh

test:
	./scripts/run_tests.sh

install: build
	rm -rf "$(INSTALL_DIR)/$(APP_NAME).app"
	ditto "$(APP_BUNDLE)" "$(INSTALL_DIR)/$(APP_NAME).app"
	@echo "Installed: $(INSTALL_DIR)/$(APP_NAME).app"

uninstall:
	rm -rf "$(INSTALL_DIR)/$(APP_NAME).app"
	@echo "Removed: $(INSTALL_DIR)/$(APP_NAME).app"

clean:
	rm -rf "$(BUILD_DIR)" .build
