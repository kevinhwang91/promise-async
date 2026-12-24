SHELL := /bin/bash
DEPS ?= build

NVIM_BIN ?= nvim
NVIM_LUA_VERSION := $(shell $(NVIM_BIN) -v 2>/dev/null | sed -nE 's/^(Lua(JIT)?) ([0-9]+[.][0-9]+).*/\1 \3/p' | tr A-Z a-z)
ifdef NVIM_LUA_VERSION
LUA_VERSION ?= $(NVIM_LUA_VERSION)
endif
LUA_VERSION ?= luajit 2.1
LUA_NUMBER := $(word 2,$(LUA_VERSION))

TARGET_DIR := $(DEPS)/$(LUA_NUMBER)

HEREROCKS ?= $(DEPS)/hererocks.py
HEREROCKS_URL ?= https://raw.githubusercontent.com/luarocks/hererocks/master/hererocks.py
HEREROCKS_ACTIVE := source $(TARGET_DIR)/bin/activate

LUAROCKS ?= $(TARGET_DIR)/bin/luarocks

BUSTED ?= $(TARGET_DIR)/bin/busted
BUSTED_HELPER ?= $(PWD)/spec/fixtures.lua

LUV ?= $(TARGET_DIR)/lib/lua/$(if $(filter luajit,$(firstword $(LUA_VERSION))),5.1,$(LUA_NUMBER))/luv.so

LUA_LS ?= $(DEPS)/lua-language-server
LINT_LEVEL ?= Information

all: deps

deps: | $(HEREROCKS) $(BUSTED)

test: test_lua test_nvim

test_lua: $(BUSTED) $(LUV)
	@echo Test with $(LUA_VERSION) ......
	@$(HEREROCKS_ACTIVE) && eval $$(luarocks path) && \
		lua spec/init.lua --helper=$(BUSTED_HELPER) $(BUSTED_ARGS)

ifdef NVIM_LUA_VERSION
test_nvim: $(BUSTED)
	@echo Test with Neovim ......
	@$(HEREROCKS_ACTIVE) && eval $$(luarocks path) && \
		$(NVIM_BIN) --clean -n --headless -u spec/init.lua -- \
		--helper=$(BUSTED_HELPER) $(BUSTED_ARGS)
endif

$(HEREROCKS):
	mkdir -p $(DEPS)
	curl -fsSL $(HEREROCKS_URL) -o $@

$(LUAROCKS): $(HEREROCKS)
	$(HEREROCKS_ENV) python3 $< $(TARGET_DIR) --$(LUA_VERSION) --no-readline -r latest

$(BUSTED): $(LUAROCKS)
	$(HEREROCKS_ACTIVE) && luarocks install busted

$(LUV): $(LUAROCKS)
	@$(HEREROCKS_ACTIVE) && (luarocks which luv >/dev/null 2>&1 || \
		luarocks install luv)

lint:
	@mkdir -p "$(LUA_LS)"
	@lua-language-server --check "$(CURDIR)" --checklevel=$(LINT_LEVEL) \
		--logpath="$(LUA_LS)" --check_out_path="$(LUA_LS)/check.json"

clean:
	rm -rf $(DEPS)

.PHONY: all deps clean lint test test_nvim test_lua
