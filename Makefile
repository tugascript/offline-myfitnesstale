.PHONY: help worktree worktree-rm worktree-list worktrees

KNOWN_GOALS := help worktree worktree-rm worktree-list worktrees
BRANCH_ARG := $(firstword $(filter-out $(KNOWN_GOALS),$(MAKECMDGOALS)))
BRANCH ?= $(BRANCH_ARG)
FORCE ?=
TREE_ROOT := .tree
TREE_PATH := $(TREE_ROOT)/$(BRANCH)
REMOVE_FLAGS := $(if $(FORCE),--force,)

help:
	@echo "Usage:"
	@echo "  make worktree <branch>              Create a worktree at .tree/<branch>"
	@echo "  make worktree-rm <branch>           Remove the worktree at .tree/<branch>"
	@echo "  make worktree-rm <branch> FORCE=1   Force-remove (discards local changes)"
	@echo "  make worktree-list                  List all git worktrees"
	@echo ""
	@echo "BRANCH=<branch> still works as a fallback."

worktree:
	@test -n "$(BRANCH)" || (echo "Branch is required (e.g. make worktree tugascript/my-feature)" >&2; exit 1)
	@test ! -e "$(TREE_PATH)" || (echo "Worktree path already exists: $(TREE_PATH)" >&2; exit 1)
	@mkdir -p "$(TREE_ROOT)"
	@if git show-ref --verify --quiet "refs/heads/$(BRANCH)"; then \
		git worktree add "$(TREE_PATH)" "$(BRANCH)"; \
	else \
		git worktree add -b "$(BRANCH)" "$(TREE_PATH)"; \
	fi
	@if [ ! -e "$(TREE_PATH)/.gitignore" ]; then \
		cp .gitignore "$(TREE_PATH)/.gitignore"; \
	fi
	@echo "Worktree ready at $(TREE_PATH) (branch $(BRANCH) checked out)"

worktree-rm:
	@test -n "$(BRANCH)" || (echo "Branch is required (e.g. make worktree-rm tugascript/my-feature)" >&2; exit 1)
	@git worktree remove $(REMOVE_FLAGS) "$(TREE_PATH)"
	@rmdir -p --ignore-fail-on-non-empty "$(dir $(TREE_PATH))" 2>/dev/null || true

worktree-list worktrees:
	@git worktree list

# Ignore positional branch goals so `make worktree foo/bar` does not fail.
ifneq ($(BRANCH_ARG),)
.PHONY: $(BRANCH_ARG)
$(BRANCH_ARG):
	@:
endif
