{
  description = "basepkgs";

  inputs = {
    nixpkgs.url = "https://flakehub.com/f/DeterminateSystems/nixpkgs-weekly/0.1";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
  };

  outputs =
    {
      self,
      nixpkgs,
      nixpkgs-unstable,
    }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
    in
    {
      packages = nixpkgs.lib.genAttrs systems (
        system:
        let
          pkgs = import nixpkgs {
            inherit system;
          };
          localePkgs =
            if pkgs.stdenv.hostPlatform.isDarwin then
              [ pkgs.darwin.locale ]
            else
              [
                pkgs.glibcLocales
                pkgs.locale
              ];
        in
        {
          # msb extracted from the same wheel uv installs for extensions.py, so
          # the CLI and the Python module are kept in sync. Updating the lock
          # file updates both.
          microsandbox =
            let
              lock = fromTOML (builtins.readFile ./pi/agent/extensions/extensions.py.lock);
              package = builtins.head (builtins.filter (p: p.name == "microsandbox") lock.package);
              platform =
                {
                  x86_64-linux = [
                    "linux"
                    "x86_64"
                  ];
                  aarch64-linux = [
                    "linux"
                    "aarch64"
                  ];
                  aarch64-darwin = [
                    "macosx"
                    "arm64"
                  ];
                }
                .${system} or (throw "microsandbox: unsupported system ${system}");
              wheel = builtins.head (
                builtins.filter (w: builtins.all (s: pkgs.lib.hasInfix s w.url) platform) package.wheels
              );
            in
            pkgs.stdenv.mkDerivation {
              pname = package.name;
              inherit (package) version;
              src = pkgs.fetchurl { inherit (wheel) url hash; };

              nativeBuildInputs = [
                pkgs.unzip
              ]
              ++ pkgs.lib.optional pkgs.stdenv.hostPlatform.isLinux pkgs.autoPatchelfHook;
              buildInputs = pkgs.lib.optional pkgs.stdenv.hostPlatform.isLinux pkgs.stdenv.cc.cc.libgcc;

              unpackPhase = "unzip $src 'microsandbox/_bundled/*'";

              installPhase = ''
                install -Dm755 microsandbox/_bundled/bin/msb $out/bin/msb
                install -Dm755 microsandbox/_bundled/lib/* -t $out/lib
              '';

              # Preserve signatures/entitlements
              dontFixup = pkgs.stdenv.hostPlatform.isDarwin;

              nativeInstallCheckInputs = [ pkgs.versionCheckHook ];
              doInstallCheck = true;
              meta.mainProgram = "msb";
            };

          sjq =
            let
              simdjson = pkgs.fetchFromGitHub {
                owner = "simdjson";
                repo = "simdjson";
                tag = "v5.3.0";
                hash = "sha256-H3VdveURQt6s/zIT2MWmxqUSdPKjNv90O/aXrcztDkA=";
              };
            in
            pkgs.stdenv.mkDerivation (final: {
              pname = "sjq";
              version = "0.4.1";
              src = pkgs.fetchFromGitHub {
                owner = "simdjson";
                repo = "sjq";
                tag = "v${final.version}";
                hash = "sha256-O+dKEj9sJGsAWLBL9ssFBhRcz2x6eR4o9WO3GWoXUzQ=";
              };
              nativeBuildInputs = [ pkgs.cmake ];
              cmakeFlags = [ "-DFETCHCONTENT_SOURCE_DIR_SIMDJSON=${simdjson}" ];
            });

          basepkgs = pkgs.buildEnv {
            name = "basepkgs";
            paths =
              with pkgs;
              [
                age-plugin-yubikey
                b3sum
                bash
                bat
                bottom
                coreutils-prefixed
                delta
                diffutils
                direnv
                fd
                fzf
                gawk
                git
                git-lfs
                gnutar
                go
                jjui
                jujutsu
                lsd
                ncurses5
                nixpkgs-unstable.legacyPackages.${system}.neovim
                neovim-remote
                nmap
                openssh
                pnpm
                rclone
                rage
                restic
                ripgrep
                rsync
                rustup
                self.packages.${system}.sjq
                sqlite-interactive
                tmux
                tree-sitter
                unzip
                uv
                yubikey-agent
                zoxide
                zsh
                self.packages.${system}.microsandbox
                zsh-autosuggestions
                zsh-syntax-highlighting
                zstd
              ]
              ++ localePkgs;
            extraOutputsToInstall = [
              "man"
              "doc"
            ];
          };
        }
      );
    };
}
