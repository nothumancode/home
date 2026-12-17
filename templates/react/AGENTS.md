Use `nix develop -c <command>` for tools. Add tools in `flake.nix`.
Run `nix fmt`, `nix flake check -L` and `nix build` from the root.
After changing dependencies, update `bun.lock` and run `nix develop -c bun2nix -o bun.nix`.
Preview with `nix run` on port 3000. Use Playwright and Bombadil for UI checks.
