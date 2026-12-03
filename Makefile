.PHONY: help worktree worktree-rm worktree-list worktrees

KNOWN_GOALS := help worktree worktree-rm worktree-list worktrees
BRANCH_ARG := $(firstword $(filter-out $(KNOWN_GOALS),$(MAKECMDGOALS)))
ifneq ($(BRANCH_ARG),)
BRANCH := $(BRANCH_ARG)
endif
FORCE ?=
TREE_ROOT := .tree
REMOVE_FLAGS := $(if $(filter-out 0 false no,$(FORCE)),--force,)

export BRANCH TREE_ROOT

help:
	@echo "Usage:"
	@echo "  make worktree <branch>              Create a worktree at .tree/<branch>"
	@echo "  make worktree-rm <branch>           Remove the worktree at .tree/<branch>"
	@echo "  make worktree-rm <branch> FORCE=1   Force-remove (discards local changes)"
	@echo "  make worktree-list                  List all git worktrees"
	@echo ""
	@echo "BRANCH=<branch> still works as a fallback."

worktree:
	@set -e; \
	if [ -z "$$BRANCH" ]; then \
		printf '%s\n' "Branch is required (e.g. make worktree tugascript/my-feature)" >&2; \
		exit 1; \
	fi; \
	case "$$BRANCH" in \
		-*) printf '%s\n' "Invalid branch name: $$BRANCH" >&2; exit 1 ;; \
	esac; \
	if ! git check-ref-format "refs/heads/$$BRANCH" >/dev/null 2>&1; then \
		printf '%s\n' "Invalid branch name: $$BRANCH" >&2; \
		exit 1; \
	fi; \
	tree_path="$$TREE_ROOT/$$BRANCH"; \
	if [ -e "$$tree_path" ]; then \
		printf '%s\n' "Worktree path already exists: $$tree_path" >&2; \
		exit 1; \
	fi; \
	mkdir -p -- "$$TREE_ROOT"; \
	if git show-ref --verify --quiet -- "refs/heads/$$BRANCH"; then \
		git worktree add -- "$$tree_path" "$$BRANCH"; \
	else \
		remote_ref=""; \
		matches=""; \
		match_count=0; \
		set -f; \
		for remote in $$(git remote); do \
			if git show-ref --verify --quiet -- "refs/remotes/$$remote/$$BRANCH"; then \
				remote_ref="$$remote/$$BRANCH"; \
				matches="$$matches$${matches:+, }$$remote_ref"; \
				match_count=$$((match_count + 1)); \
			fi; \
		done; \
		set +f; \
		if [ "$$match_count" -eq 1 ]; then \
			git worktree add --track -b "$$BRANCH" -- "$$tree_path" "refs/remotes/$$remote_ref"; \
		elif [ "$$match_count" -gt 1 ]; then \
			printf '%s\n' "Branch '$$BRANCH' exists on multiple remotes ($$matches); create a local branch explicitly first" >&2; \
			exit 1; \
		else \
			git worktree add -b "$$BRANCH" -- "$$tree_path"; \
		fi; \
	fi; \
	if [ -f .gitignore ] && [ ! -e "$$tree_path/.gitignore" ]; then \
		cp -- .gitignore "$$tree_path/.gitignore"; \
	fi; \
	printf '%s\n' "Worktree ready at $$tree_path (branch $$BRANCH checked out)"

worktree-rm:
	@set -e; \
	if [ -z "$$BRANCH" ]; then \
		printf '%s\n' "Branch is required (e.g. make worktree-rm tugascript/my-feature)" >&2; \
		exit 1; \
	fi; \
	case "$$BRANCH" in \
		-*) printf '%s\n' "Invalid branch name: $$BRANCH" >&2; exit 1 ;; \
	esac; \
	if ! git check-ref-format "refs/heads/$$BRANCH" >/dev/null 2>&1; then \
		printf '%s\n' "Invalid branch name: $$BRANCH" >&2; \
		exit 1; \
	fi; \
	tree_path="$$TREE_ROOT/$$BRANCH"; \
	git worktree remove $(REMOVE_FLAGS) -- "$$tree_path"; \
	rmdir -p -- "$$(dirname -- "$$tree_path")" 2>/dev/null || true

worktree-list worktrees:
	@git worktree list

# Ignore positional branch goals so `make worktree foo/bar` does not fail.
ifneq ($(BRANCH_ARG),)
.PHONY: $(BRANCH_ARG)
$(BRANCH_ARG):
	@:
endif
