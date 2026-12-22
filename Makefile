# Dotfiles Management Makefile

.PHONY: install setup clean help

# Default target
help:
	@echo "Usage:"
	@echo "  make install  - Symlink dotfiles to your home directory (uses GNU Stow if available)"
	@echo "  make setup    - Run bootstrap.sh to fix machine-specific paths and check dependencies"
	@echo "  make clean    - Remove symlinks created by 'make install'"

install:
	@if command -v stow >/dev/null 2>&1; then \
		echo "Using GNU Stow for installation..."; \
		stow -t ~ . ; \
	else \
		echo "GNU Stow not found. Falling back to manual symlinking..."; \
		ln -sf $(PWD)/.bashrc $(HOME)/.bashrc; \
		ln -sf $(PWD)/.profile $(HOME)/.profile; \
		ln -sf $(PWD)/.xinitrc $(HOME)/.xinitrc; \
		ln -sf $(PWD)/.xprofile $(HOME)/.xprofile; \
		ln -sf $(PWD)/.Xresources $(HOME)/.Xresources; \
		ln -sf $(PWD)/.config $(HOME)/.config; \
		echo "Manual symlinking complete."; \
	fi

setup:
	@chmod +x bootstrap.sh
	@./bootstrap.sh

clean:
	@if command -v stow >/dev/null 2>&1; then \
		echo "Using GNU Stow to remove symlinks..."; \
		stow -D -t ~ . ; \
	else \
		echo "Manual cleanup (be careful!):"; \
		echo "rm $(HOME)/.bashrc $(HOME)/.profile $(HOME)/.xinitrc $(HOME)/.xprofile $(HOME)/.Xresources $(HOME)/.config"; \
		echo "Manual cleanup required if stow is not used."; \
	fi
