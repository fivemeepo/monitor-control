# Command Line Tools ship Swift Testing's macro plugin outside SwiftPM's search path.
TESTING_PLUGINS := $(shell xcode-select -p)/usr/lib/swift/host/plugins/testing
TEST_FLAGS := $(if $(wildcard $(TESTING_PLUGINS)),-Xswiftc -plugin-path -Xswiftc $(TESTING_PLUGINS),)

.PHONY: build test install uninstall
build:
	swift build -c release
test:
	swift test $(TEST_FLAGS)
install:
	./install.sh
uninstall:
	./uninstall.sh
