Use `nix develop -c <command>` for tools. Add tools in `flake.nix`.
Run `nix fmt`, `nix flake check -L` and `nix build` from the root.
After changing dependencies, update `bun.lock` and run `nix develop -c bun2nix -o bun.nix`.
Use `nix run` for the UI on port 3000 and `nix run .#api` for the API. Review the UI with Playwright and Bombadil.
