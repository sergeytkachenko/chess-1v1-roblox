REPO := sergeytkachenko/chess-1v1-roblox
DASH = $(if $(findstring =,$(firstword $(MAKEFLAGS))),,-)
FLAGS = $(filter-out --%,$(filter -%,$(DASH)$(MAKEFLAGS)))
DRY_RUN = $(or $(findstring n,$(FLAGS)),$(findstring q,$(FLAGS)))
PAUSE = $(if $(filter Windows_NT,$(OS)),ping -n 4 127.0.0.1,sleep 3)
NOT_FOUND = $(error Publish run not found, but it may have started: see github.com/$(REPO)/actions. Also check "gh auth status" and that gh is 2.87 or newer)
START = $(notdir $(shell gh workflow run publish.yml --repo $(REPO) --ref main))
FIND = $(if $(shell $(PAUSE)),)$(shell gh run view $(1) --repo $(REPO) --json databaseId --jq .databaseId)
WAIT_FOR = $(or $(FIND),$(FIND),$(FIND),$(FIND),$(FIND),$(NOT_FOUND))
RUN = $(if $(DRY_RUN),RUN_ID,$(call WAIT_FOR,$(or $(START),$(NOT_FOUND))))

.PHONY: help publish
help:
	@$(info make publish - test main on GitHub and publish it to Roblox)

publish:
	gh run watch $(RUN) --repo $(REPO) --exit-status
