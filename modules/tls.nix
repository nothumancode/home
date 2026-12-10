# Zscaler intercepts TLS on this network. Its root CA is in the Arch system
# bundle, which Nix-built tools (openssl, curl, node, uv, python) already fall
# back to. These variables cover tools that ship their own CA list instead.
#
# Nix builds don't read them: fixed-output fetchers get the bundle from the
# daemon, set outside this repo in /etc/nix/nix.custom.conf:
#   extra-experimental-features = configurable-impure-env
#   impure-env = NIX_SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt
{ ... }:
let
  bundle = "/etc/ssl/certs/ca-certificates.crt";
in
{
  home.sessionVariables = {
    # OpenSSL-based tools built outside Nix, uv and its managed Pythons, httpx.
    SSL_CERT_FILE = bundle;
    # requests in virtualenvs: PyPI's certifi lacks the Zscaler root and
    # ignores SSL_CERT_FILE.
    REQUESTS_CA_BUNDLE = bundle;
    # node binaries not built by Nix (bundled in tools and editors).
    NODE_EXTRA_CA_CERTS = bundle;
  };
}
