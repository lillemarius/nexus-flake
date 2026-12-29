{
  description = "Nexus CLI";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    nexus-src = {
      url = "github:fw-ai-external/nexus-cli/main";
      flake = false;
    };
  };

  outputs = { self, nixpkgs, nexus-src }:
    let
      inherit (nixpkgs) lib;

      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];

      forAllSystems = lib.genAttrs systems;
    in
    {
      packages = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          nodejs = pkgs.nodejs_22;

          packageJson =
            lib.importJSON "${nexus-src}/packages/setup-cli/package.json";

          nexusSource = pkgs.buildNpmPackage {
            pname = "nexus-cli-source";
            version = packageJson.version;

            src = nexus-src;

            postUnpack = ''
              sourceRoot="$sourceRoot/packages/setup-cli"
            '';

            inherit nodejs;

            # Requires packages/setup-cli/package-lock.json.
            # Replace with the "got:" hash reported by the first nix build.
            npmDepsHash = lib.fakeHash;

            npmFlags = [ "--omit=dev" ];
            npm_config_ignore_scripts = "true";
            npm_config_audit = "false";
            npm_config_fund = "false";

            dontNpmBuild = true;

            installPhase = ''
              runHook preInstall

              mkdir -p "$out"
              cp -R ../.. "$out/"
              rm -rf "$out/.git"

              runHook postInstall
            '';
          };

          nexus = pkgs.writeShellApplication {
            name = "nexus";

            runtimeInputs = [
              nodejs
              pkgs.git
              pkgs.curl
            ] ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [
              pkgs.libsecret
            ];

            text = ''
              exec ${lib.getExe nodejs} \
                --disable-warning=ExperimentalWarning \
                ${nexusSource}/packages/setup-cli/bin/nexus.mjs "$@"
            '';

            meta = {
              description = "Nexus CLI for Fireworks AI";
              homepage = "https://github.com/fw-ai-external/nexus-cli";
              mainProgram = "nexus";
              platforms = systems;
            };
          };
        in
        {
          nexus-cli = nexus;
          default = nexus;
        }
      );

      apps = forAllSystems (system: {
        nexus = {
          type = "app";
          program = lib.getExe self.packages.${system}.nexus-cli;
        };

        default = self.apps.${system}.nexus;
      });

      devShells = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        {
          default = pkgs.mkShell {
            packages = [
              pkgs.nodejs_22
              pkgs.git
              pkgs.curl
            ];
          };
        }
      );
    };
}
