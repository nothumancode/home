# Nix templates

Choose `typescript` (Bun), `react`, `monorepo` (Next.js static export and a Bun API), `python` (uv), `rust`, `shell` or `zig`.

```sh
nix flake new -t "$HOME/.config/home-manager#python" my-project
cd my-project
git init
git add .
direnv allow
hk install
```

Run `nix fmt`, `nix flake check -L` and `nix build`. Add new files to Git so Nix can see them. Without direnv, use `nix develop -c <command>`.

- [nix-direnv](https://github.com/nix-community/nix-direnv) caches the shell. Each flake pins [unstable Nixpkgs](https://docs.determinate.systems/flakehub/concepts/semver/) and uses your configured Nix caches.
- Use [Hegel](https://hegel.dev/intro/getting-started) for property tests, `lean` for proofs and `tlc` for TLA+ models. Bash and Zig run Python property tests from `tests/`.
- In Zig, `zig build test` detects leaks with `std.testing.allocator`. After building, `nix develop -c time -v ./result/bin/app` shows peak memory.
- After changing Bun dependencies, run `bun2nix -o bun.nix`.
- Preview the UI with `nix run` and the API with `nix run .#api`. In a second shell, run `playwright screenshot --channel chromium http://127.0.0.1:3000 page.png`. Once the page has interactive elements, use `bombadil browser test --headless --time-limit=10s http://127.0.0.1:3000`.
