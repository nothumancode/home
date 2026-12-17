pkgs:
let
  wheel =
    {
      aarch64-darwin = {
        platform = "macosx_11_0_arm64";
        sha256 = "63d91b8bbd5c8d6731779fe9aec9110543ac887793a1810802bdfac2467d456d";
      };
      aarch64-linux = {
        platform = "manylinux2014_aarch64.manylinux_2_17_aarch64";
        sha256 = "0d08337b2d19e8db76d2d4cd7e57276d1f45af8611c20505c28ddb0a83d73567";
      };
      x86_64-linux = {
        platform = "manylinux2014_x86_64.manylinux_2_17_x86_64";
        sha256 = "07aefde9071af2b46c4c1c80417faa1ec30f07cafb9d3b7d406bd42cd41c0bc5";
      };
    }
    .${pkgs.stdenv.hostPlatform.system};
in
pkgs.python313.withPackages (ps: [
  ps.pytest
  (ps.buildPythonPackage (attrs: {
    pname = "hegeltest";
    version = "0.5.9";
    format = "wheel";
    src = pkgs.fetchPypi {
      inherit (attrs) pname version;
      format = "wheel";
      inherit (wheel) platform sha256;
      dist = "cp313";
      python = "cp313";
      abi = "cp313";
    };
    nativeBuildInputs = pkgs.lib.optional pkgs.stdenv.hostPlatform.isLinux pkgs.autoPatchelfHook;
    buildInputs = [ pkgs.stdenv.cc.cc.lib ];
    pythonImportsCheck = [ "hegel" ];
  }))
])
