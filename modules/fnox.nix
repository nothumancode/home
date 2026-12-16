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

  macStudioRecipient = "age1pq1n0vxhd7rz93wqhammdnv9wjdrcr6fq76rhu8wx2txwwhvk6d0rucljau498s2cqc0zugu4yhw7qrqxjqrynxccarpdq8jwjvmy9h8v45zr6mqfrmxy2u0g9s0z2eqmljs7rnwatw59a69rqu8s92xv3ffpw6t9xum2cfmcp7l59xrzc8ykt3jv0kzptww89yjpz6mwu449exqvz22kkhnav2urrp8cj9c0gkezaafvutecm046tpm5ze3gsffrqk5jsucjvygamkg02uv0ephvkrazj9vfrxgqvq9ts8nrtxyhxq5n8e6np8h7xqj0wzx0v3p948r09gy2c58serqnwehpap0nvkm204zfcpvtxxys0g8kvajyh2777edd4t2s9gx0pzvfxexew4xwkytgxvxvz3m7l9qh47x40caq3fpv6657rhuhhs3g40trmgmyg0qq4grqxrw8eqe2pj29vv2cy8wa35upg6g72m8rvax07rx70qpwvxd4up603480xf2d2z0sskvcz6r3xx3u7ujlz0jjl8c4m4edatr8efq9ufxk22tny0z33v6dgkmez6tj75hzdjvwzzlg4ywdngmj6ekrg59dvmzpg25eclp2qa30v8mm7g47w9nx8l6pqk72fwqd2st653exwhgyc2w5gp07pn4frnenu4th5hjkc6k470ghqgvtrc6tys9kk3f9j7c7auz3gg8y62kdp3crpp0nec7jnusx47spjerx6e8ud64qvujwayx9xq4zthnt4gcxkrt8g0n29vn5ny9a4gy7384zxuzcjwff4e7jswu94k0c8cyhrfypce0970c49vml53swp58wtxs0ef420w2h93ng6tf3lnseypwyl033xl49d9pttgtvqtdqqppssf6vkpha6r064r5eyy0ctm5jrvy9yexaa0updt24v8c56lsegxyc9pvgjgxpcqfqntttw6gt0flscr3fggez96ja3rw3uawr9uvgfusnpftgpsha8jyrmwsk59uj33eqc7jga5cmcq4qlvyxwjp3zdgjgua8fvz996y5xt55wvkscp49r3ll43h4gqjcqq0rx58qjdpu3nw853s5csfeesrr98l9ep7v3cykz3h6yuhcqtgltf5z02xfuz252t3f2qs5gqx2wnrduce6nmyavkdv5vz7y2kgtkgakf8fk046wv074xctjjyc745yfpjnq4dvpeea4fgjenf8632z8rlqsl3mkyg7nupath2cvdprx64uegg3mfkrphg5mdg4xah9qnew575emu0rhmek4zw5st55ehcs9w6am9egyuvp8ncsy60dh4j3yjduahtzlc58zssnlhd3ff4dnm7dmy7egq42tp58plx7mgmwzk2p5f63hmnhxfs9tvhd3vszfc4hvf8fzc5ac9cd48mxhsgsgyjvd4mml43qy8rx0dv3lvqv3maw3rauke905n5tqdug4q8u4z8qmnhuw5thqfqwyhzjj7tg44neectwmr3mqzfgdf2yukhgyxvuuvmm8rza0s3y6qp207gue4yg3mjjl3wtg5cwdz9sm2e24m59nty20fskx7gr4qp3549fzz6p4u4rztculxv09slvujjdt8n5p8w2pj5gv0wh06zc3z2fjcwms2f98xcc2xcw5rkuevfcjhj72gzdufzy8a2a4cg9pyx34gjw4q3f8gyda5z2h8vsrtecn2ftegtzq4rzpujlj69dpfterr4nxp9se2hjytk2qz5gr2n5gvr566v406xragxra6fq34ec9g2ef6ss9ezx4ejm6jaga284zfwems03ts2t8aj0rvc3996f8macne53kkarmujscz35n45avn37n4460cwu45sw87dpmcefxkxdzw0vuyajapn9h30u7t49ajw6ueha5cl8lpwyww0rvljt32psqd5j2p";

  beelinkRecipient = "age1pq1k7e8hylcw733j705yp62p6qux4x2e0rgq0fvxpaldqdhq56l0yu80uw8gxahjwne63mpdh975qqhepeqflz4dq4pl0rwgxpc0lmtzwn3cm2t9yhw8s5cx4t5akak95a8ka84qkzxldetqcrsl8setmw8tnujsqadl3ualczh9cgg9htsr8e5vqxm6ynge3s9n7d8pnztv4vsw24nvl9sgvedzaptmt6qgd7aq0zggcu7xg46e6thdv830xkyf0vjgfnseknmyfnxp4e9p094ngcwedpmv9g8yv42p8hh3va7hqwxurpj8jn09ssegte2ta0rvfqnk504r5dk6sekqsuc5c7d2a3jvr843u65ezaqmle8qn4xr3uxuqsekspdvq2pq0znx02sev9cw9fhztra33cjkjygtz2skhuqkd3274cr3gzn45f25lteej4qaqp4l3cdssvkjxr8jy85fp8g6u479q5smknhd6xc2cxevch6pgnxvfyd77s5pvkj9gu4fd7dska50uqaqxshwf2hwvmk02jpts3sqw6tlstkfeuus6zy8zfaq9e22aamh539n6e4ct5qyrs7v958qwkt076jzsmtvg4vdg44qu25z7n8yj5yy6ks5wp0wt42eznru664pjq4x53gwj09hq525a5y7we8h0rm6rt8449nfzpacaccafkdjlax96vhfa06pwulyxpfeqwfj3t4my6vr6l5gzth6fxadg69pgkq472tk2nq0wjf63hq54fd8leshe2zy77gfpku4zaejcrfqcfhv7chwk9hqw63x56jwnqjzp5e2apt5mgvvp5p2ymfrsyclqnt7v2yp8mpnjf5t200secf2cpctlmqz48lktrkqvyv2ft4zdfvufdq8gltc8ekcytvzj6v7gtymaqx8yctch8qe38xswnj27f6uztr5dhktrdu8vq9qpjunlv4jqck3fr99j868r9k9cq3ajv2qqm45gjaqyj4q6jh4k9srf2mreuuq4s5ymn0kw5gnjvysusn69gf53psnzx82fvvgx5mpk996tv6wnjgv9zncsm2ugqezskpmqxf9hf82dqw5a55552em64e7nz9f7j4rx6wmx79sdjm48wzxln5suqlkxk48yqh2yrhq6529nnrzlxuk0ghtqqm2v5rexfm52qhea2pwsxk6zum9sw8nyak9zrj07yrj8axnqy3xk64g9zg6tht2wx3z8whhjjldlzfq8en0ejvemly8f9fvk8wkyvfk4yvhhaygpzhwl8f3xercaktn6g39xpr9k4vgeayue6vecf83kg3p0ps8vvkzn7x4vv3vwd0c8mspm8h2sqnhy6y7wz3dzg2gzpklm2r5ecnhwzv3g79e9alhx5plxhvs92gxvdrkkr7q6ereh9qnz5xwn0c4j6754y74rqzg2zrlueyqecahqa0g6pu6n9nngvr6unue7sa8ydxz2dp0ykvw3fyam6ycrcq26rh5yjl66t9u5wqcjfhpql0g6rtrjywtzr9hrmjhyt2j8nah8qys76hxczm5kuuzmvgpn7yvlfgqxkl2sdw353kk99kd2e7p0nfcavlaf788m92eqgy248s92n8n9pv8jsulrfgh4yxf7nurx9wr22f6wq5nhnntshc3qdy2k7vqkp7wddfamen67ny8wyvng8kdwpwcetc5nxgcz7sngg9kqq82uslr6qmhn4msy4syl6t88u5qdryacuk8tyhm4ntvg7n9x9tqenpm36l6ws9jtmmpglrtjwy9jkgyzj44y4h0wjkcunlkqw42zay84qq8xm585vp27pr3vx3zktdekwd7fmkcqkhfjvyqtcczpqhmfnwu2ru87kvp5rzdj6qmnmzn4agrfdwggknlnshsueqszdjufn8wfj9wzzkrmtudu7lyv5yljz49cqvsdyu";

  macMiniRecipient = "age1pq1eztuyt492et3vm0stwlqa0q0hnsjulnp45lttgz98jesta7t2fsuasvm32nu4gc5z4xmhztamu5rnwzecq532rsjmfuxncg6pcf5s0m5g8xtpnqxzj0ktafuq9uq5d7rncjkey3nweasn99564v6606vysyk3pzu3vmp0p2lrfd5t0zfpfutg609lzxe99fsqlaqynux4tys3sqcupnhqvr49grhrxp4hufgkyhaesx5dvp9ry7qgfr9vft7ykhcrwe7xwgsv949em6etl06f39cewgqgq376vf80ue62e8r230fgmzw6mr79gvkpqdh4ga00r3sqwcks9rwe79cdj6gxgktfdjduqekjkzs4numjwnycknr0tkxvzxqgjwx9dxy7079qjw35xvjuvlz7djl0qj87qnpp6ccznkhfg6ddesajx9kxw6eq3zgqq4vq72kw6s2jg96sek646r8cpk3yvxy4dsaddunkzzv3afvs8dh3dqs0j34wpquz26xrjmj3y4d5uscs5ekaeq6hm348d53sjsqqxkel53frmptnqk4wylqj4tzu9023nre5fjkrvy2d8sfzlwe83c98sr2c32qs32znm0p3xfrhjpfdtzd6ddkgg66te2gxyzypnpghzcc7xmtw663rd8jgex36jlxuakvzv6kgncjpj2se3yl537uew5g2454cjtjyyxexzej7qm5awzujyxx57wjq4g4rgngyzumvyzh5cphjtyq0kqgt34q5peemz3frmpj8ulxy8f4559zfyy049clgsyp87f33ew8v8dsmn9exsjlstq9n8xydt6lh2y55kmtxvdg8ffr9yc50csvdg8lczkvxkvqm39zqqx3jjlvcjau9wtcmd3hwfxy5a430awjkcszz0prquppg7r3s3nyf2jd99pjysrd75gfhwtp70ryq4x6ny4pw8zz24qayzy5c4sszqpxj87p2vhamz52622z7czqqxwvr97zcc3v85g6fdvelgdeta85q40gq3s5uuckneqj22akrwvztskagmxcq8zn05r423kydatatvm82g7qr6sw6ldyseu8sshs3nlvjcs37vkfjjjeaza2gtv9xy3563pr7536zdz2lgg6dxrjs6xyjsk3nzkzhxsmrkpgz8keys84ypzr05td7xge5d65n24w0rx4af8lngplly2rlunyyg5jja7fyy303upafvrc6exyz64h0na2cqcu5gd88qcsxguyfnf2ynrj3yvrkg2hruqqky2cw73cv327q6esnam03sxt3nyc5r3gnpe26frtxvd37y35awshk4edwzqqhj5gt5jvrdese78vvs4u2vdfx3t3u0z2nsesfmwr2u45pfssv36aezcgkrjz6k3vy20qqyfhaqc4qd22pljec6pmc6l630s5gqm4ppzawac3em7vvlpypypfcpg8stpntrqk4qn253lgwk8rcgtag6qmrr5rd6n80detk646p2fts7callvj3wkst6fzynzxexguu7fuxqkrj3vfep5hx6n2436f8k5x3tzvjcc9hkfngcqm8qtt3ysqr5e4mc83zmd8pgsrqg64zfjmvgarwggqt9ufc4vp9f96ygtz023hdpmtsx9wfq8af30f87kfhjredmm42wmy4y7rg2fzfyaucjgqppfsspd35vj282us6wt574crt22tf7f3wmpkkvmep7k8e7uzng4q3zau27d3hj5hgdenztfvdvzkcu70jncjcanju7deqz3ek3fhv2hfwf2flzl6tu2yd078vt8qczuw9zhhuxf9cefj20wvdepejdmtj3qxl38y3x8d07cjzl6n6xj9h4une64lg4f6gmsgpdmnn6dtqudn3slrxm3yg9p578kl9f3gncfzwstmx5fcxn0w9hz5sseu6fvzedsgxntt0g72mztc";
in
{
  # Home Manager's built-in module; the binary above replaces nixpkgs' build.
  # No global config: with `settings` empty the module writes no
  # ~/.config/fnox/config.toml, so projects bring their own fnox.toml.
  programs.fnox = {
    enable = true;
    package = fnox;
    enableBashIntegration = pkgs.stdenv.hostPlatform.isLinux;
    enableZshIntegration = pkgs.stdenv.hostPlatform.isDarwin;
    settings = {
      default_provider = "doppler";

      providers.age = {
        type = "age";
        recipients = [
          beelinkRecipient
          macMiniRecipient
          macStudioRecipient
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

      providers.gcp-kms = {
        type = "gcp-kms";
        project = "default-rodat";
        keyring = "sops";
        key = "sops-key";
        location = "global";
      };

      secrets = {
        DOPPLER_TOKEN = {
          provider = "gcp-kms";
          value = "CiQATNIwQcG74OohN2scmInqwK6NiD1LKuRb7e/S4wsIiMRUSkISWgD1/kzxkk6lXlK19ITFo3okQQhDjQzkLmbN9TYdxO6K7BJkMplE2yNUp0zjPvgyttuHVqFfUcyKV3KM9abEAire1sMTJz6uDVnS53JsHax8LoH+Rxy4IYCp/A==";
        };
      };

      profiles.govee = {
        default_provider = "doppler-govee";
        providers.doppler-govee = {
          type = "doppler";
          project = "vault";
          config = "govee";
          token = {
            secret = "DOPPLER_TOKEN";
          };
        };
        secrets = {
          GOVEE_API_KEY = {
            value = "GOVEE_API_KEY";
          };
          GOVEE_LAMP_ID = {
            value = "GOVEE_LAMP_ID";
          };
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
