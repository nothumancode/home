let
  template = path: description: { inherit path description; };
in
{
  typescript = template ./typescript "TypeScript with Bun";
  react = template ./react "React and TypeScript with Bun";
  monorepo = template ./monorepo "Bun workspaces with Next.js and an API";
  python = template ./python "Python with uv";
  rust = template ./rust "Rust with Cargo";
  shell = template ./shell "Bash";
  zig = template ./zig "Zig";
}
