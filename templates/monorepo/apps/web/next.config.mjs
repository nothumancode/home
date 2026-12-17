export default {
  output: "export",
  generateBuildId: async () => "local",
  webpack(config) {
    // Avoid hashing the temporary Nix build directory into module IDs.
    config.optimization.moduleIds = "size";
    return config;
  },
};
