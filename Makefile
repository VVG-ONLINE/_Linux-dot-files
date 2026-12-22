# Dotfiles Management Makefile
#
# Layout: dotfiles live at the repo root (.bashrc, .config/, .local/, ...).
# We stow the repo ROOT into $HOME, ignoring everything that isn't a dotfile.

.PHONY: help install setup clean

help:
	@echo "Usage:"
	@echo "  make install  - Symlink dotfiles into $$HOME (GNU Stow preferred)"
	@echo "  make setup    - Run bootstrap.sh (verify deps + fix Qt color-scheme paths)"
	@echo "  make clean    - Remove symlinks created by 'make install'"

install:
	@if command -v stow >/dev/null 2>&1; then \
		echo "Using GNU Stow..."; \
		stow -t $(HOME) --dotfiles --verbose . ; \
	else \
		echo "GNU Stow not found. Install it first:  sudo apt install stow"; \
		false; \
	fi

setup:
	@chmod +x bootstrap.sh
	@./bootstrap.sh

clean:
	@if command -v stow >/dev/null 2>&1; then \
		echo "Using GNU Stow to remove symlinks..."; \
		stow -D -t $(HOME) --dotfiles . ; \
	else \
		echo "stow not available; cannot clean automatically."; \
		false; \
	fi
