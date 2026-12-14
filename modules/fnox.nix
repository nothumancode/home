{ pkgs, ... }:
let
  # Upstream's release binaries: newer than nixpkgs' fnox and only downloaded
  # and unpacked, never compiled. Linux uses the static musl builds, so no
  # patching is needed. To update, bump `version` and refresh every hash with:
  #   nix store prefetch-file https://github.com/jdx/fnox/releases/download/v<version>/fnox-<target>.tar.gz
  version = "1.52.0";
  targets = {
    x86_64-linux = {
      target = "x86_64-unknown-linux-musl";
      hash = "sha256-kRJSDKc/OhPtzf2C87E6S1s6en2uIwopOnKf4XZi2Rw=";
    };
    aarch64-linux = {
      target = "aarch64-unknown-linux-musl";
      hash = "sha256-xb2kcQkfVoFWSN/zLQ1wmoLifKXWyfXvoXQfych7ZDI=";
    };
    x86_64-darwin = {
      target = "x86_64-apple-darwin";
      hash = "sha256-N3DaAdwUVk+itG/ZiZWYczEqW9HxEw+HCKGJan5PKIg=";
    };
    aarch64-darwin = {
      target = "aarch64-apple-darwin";
      hash = "sha256-+Pus8qXpMsKETFYUTKIXSaFa3ZLURQXNG/U65uZ1hw8=";
    };
  };
  release =
    targets.${pkgs.stdenv.hostPlatform.system}
      or (throw "fnox: no release binary for ${pkgs.stdenv.hostPlatform.system}");

  fnox = pkgs.stdenvNoCC.mkDerivation {
    pname = "fnox";
    inherit version;
    src = pkgs.fetchurl {
      url = "https://github.com/jdx/fnox/releases/download/v${version}/fnox-${release.target}.tar.gz";
      inherit (release) hash;
    };
    sourceRoot = ".";
    dontConfigure = true;
    dontBuild = true;
    installPhase = ''
      install -Dm755 fnox $out/bin/fnox
    '';
    meta.mainProgram = "fnox";
  };
in
{
  # Home Manager's built-in module; the binary above replaces nixpkgs' build.
  # No global config: with `settings` empty the module writes no
  # ~/.config/fnox/config.toml, so projects bring their own fnox.toml.
  programs.fnox = {
    enable = true;
    package = fnox;
    enableBashIntegration = true;
    enableZshIntegration = true;
    settings = {
      default_provider = "doppler";

      providers.gcp-kms = {
        type = "gcp-kms";
        project = "default-rodat";
        keyring = "sops";
        key = "sops-key";
        location = "global";
      };

      providers.age = {
        type = "age";
        recipients = [
          "age1pq1eztuyt492et3vm0stwlqa0q0hnsjulnp45lttgz98jesta7t2fsuasvm32nu4gc5z4xmhztamu5rnwzecq532rsjmfuxncg6pcf5s0m5g8xtpnqxzj0ktafuq9uq5d7rncjkey3nweasn99564v6606vysyk3pzu3vmp0p2lrfd5t0zfpfutg609lzxe99fsqlaqynux4tys3sqcupnhqvr49grhrxp4hufgkyhaesx5dvp9ry7qgfr9vft7ykhcrwe7xwgsv949em6etl06f39cewgqgq376vf80ue62e8r230fgmzw6mr79gvkpqdh4ga00r3sqwcks9rwe79cdj6gxgktfdjduqekjkzs4numjwnycknr0tkxvzxqgjwx9dxy7079qjw35xvjuvlz7djl0qj87qnpp6ccznkhfg6ddesajx9kxw6eq3zgqq4vq72kw6s2jg96sek646r8cpk3yvxy4dsaddunkzzv3afvs8dh3dqs0j34wpquz26xrjmj3y4d5uscs5ekaeq6hm348d53sjsqqxkel53frmptnqk4wylqj4tzu9023nre5fjkrvy2d8sfzlwe83c98sr2c32qs32znm0p3xfrhjpfdtzd6ddkgg66te2gxyzypnpghzcc7xmtw663rd8jgex36jlxuakvzv6kgncjpj2se3yl537uew5g2454cjtjyyxexzej7qm5awzujyxx57wjq4g4rgngyzumvyzh5cphjtyq0kqgt34q5peemz3frmpj8ulxy8f4559zfyy049clgsyp87f33ew8v8dsmn9exsjlstq9n8xydt6lh2y55kmtxvdg8ffr9yc50csvdg8lczkvxkvqm39zqqx3jjlvcjau9wtcmd3hwfxy5a430awjkcszz0prquppg7r3s3nyf2jd99pjysrd75gfhwtp70ryq4x6ny4pw8zz24qayzy5c4sszqpxj87p2vhamz52622z7czqqxwvr97zcc3v85g6fdvelgdeta85"
          "age1pq1gt4xeql5hl6czgg6q9yg35z6lfvr0afjr7uwjelr5angjxy58z6vvm7ze6f9k668df76y9d22c6ye6ex0hfpx0592s9h6u44xrvve92ne3dnf8a47fw9lz708s3guy33x5u08zl8z73tk5vmt8s2mkjpd2908szvydna5tqksv68nh04nk6jtt8k73yqe6ulv3g27ewmvfsycqnvq7gctxtmwkumpz4hwct5yrlzg967v94ctan6nft3ww5a2wrmkj4n89e3prrtzt2hhf6zq95a5eaw33md6ccqda32gfz8ses7pz8cww3v32jeu06e2vcxzpe6yjy7v6zwucpnlfhhn4dny5eh57lxvy58vcp2f4azvus4dzf7xpf0g23wv8qqtksq0crx3tv9fq5n45zzkmg8xtchcek9z0pf9j5ppy6yp5fqzs5rkau3kmj2ugulj0ztjwtrc6fsfhv6pvc89d6x0x7phrg427gh0swatyhg2wmmrqsg22zhg90vpp7cwr2gmphhxjufezv3tygtf0qmxnrjk5kj7epld6xvenp2jz0jtn8fv5wyrytrm5vjw6vy5g7ewkx7xxsjdepmjl9hegjm87gdxla0yrpgllx8mcqhuu3rn68ct0nfk2zer6cjtugr8m53kzq7xeehw3c945u6tzau5q7z2wwtz0cwuqqlwcqhy65sqkvp8fz4stjxmq9u8yad6ap6tmcjrcwpj9jhp8r70xuw392tex3gsp8d98feq5qz2r9eh86twf45dgt8e23a5wjahw9jy8ef3x0ud4f3xx6x03xvr44js09gfqetqf0qty7w3wdaywr5kxwyalshd94lns3q6gcxcaj9ku96r3j9dpuhzl7luurxncv86q4vsyzmy4xhyd5zdxzcglpgp45p9aq9pa7xckap5aexm4rdsre9jmf9z8gxhq93j2xwjzuq0gzses3rvwfjpv3p27natz2qdkt8wzfc4q5r5um6jgzkpdfdwnqtjtlzh88gw408a2zs66aqnfzhtsgps0ae42pq5kwzf262pz3t8my62y6gtstsggu8spr6wqtj0l7tkgwgnd4znzje8nyyn99fsm6msrz04rgut2kh3geh8tmprf2nh7le3qha9gy242rkyaczza4yhcmkz8j8wmz383pz0ryhx9mpyc86f982mgj83xnavn4p30tzcw9lhx2xqarxfuz93mq4ezv9krj789weywn04p50836ncke4xun6gll7yw9drusmrhvf953c3cfmjx2ejx0k7kuevw3t0u2u5hzthjkwdgl9xdz9jarnzal62uvhr2p9xn82tpquc9zmjrxczz6708lv3fuvazgvj44u0nuupnvpeyyyzxensq53nxy56cuczjnwntd57z0k7hqf3f4kx4ctsat940jwu2gwywxgt6d8kxqg068lyh4yg94fjucmkuxgme04g4wn4x396uz3d23hwfg4m7typnw9h9qhvlrqy2ryclfm6wfr8ynxwvlnwadd0fcqgtvf4grzwsz9vhaqcwz2j2p7pdkgxy79806gx03u0z4d04xq4lgnpv46vfnqguz0vqlew09y9tyg8224jdu6pf80gd38jh9kqjvmqpq95s5mwkcqz2nl99gnd4v3thvnpvf9t2vz523k47mcr3p89ev90ngrnsg6ksrh33ndvtrereq2vchgq9tgc22nudzlvdtc4tmk09zjzxn45g5wmz6zwl3u3rr3hphywnga29s9f7rytq23cfvvfhufcerjkkghnjz37gm583kuqdhm43yg6k03dz6zvvp9llvynfug5dnayvk8x3gs6stfxpqphg26mzxtmhta57trdsctkqy9v0q38sttxudpm9u2qyvwrtdwg66wvxpxqftn27tjcjgkxm2k2yeuuwhmcuh93yrtzsqhutac"
        ];
      };

      providers.doppler = {
        type = "doppler";
        project = "vault";
        config = "prd";
        token = {
          secret = "DOPPLER_TOKEN";
        };
      };

      secrets = {
        DOPPLER_TOKEN = {
          provider = "gcp-kms";
          value = "CiQATNIwQW4sx6UkQ6wV0Kjsw/rJxMiLuYDDwqS1Q2mqSTXTEAQSWgD1/kzx+t91knDO2GpHk6iy6UTrWIt0pBbeELQtXSmuiZ03eIc4kFua8SUZxyRAOBbXp4KVsTKZ0pJ/0B92HCwatedxwSfPo+WhfDTbehffTgy0z3JsMku+Zw==";
          env = "false";
        };
      };

      mcp.tools = [
        "get_secret"
        "exec"
        "request_secret"
      ];

      daemon.enabled = true;
      daemon.share_across_commands = true;
    };
  };
}
