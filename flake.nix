{
  description = "Dev shell that supplies Task and the pinned Bun";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { nixpkgs, ... }:
    let
      # Must match packageManager in package.json and the Dockerfile: the tests
      # fail on Bun 1.5. The hashes come from the release's SHASUMS256.txt.
      bunVersion = "1.3.14";
      bunReleases = {
        aarch64-darwin = { target = "darwin-aarch64"; hash = "sha256-2LliIYKK1vl6x6wKt+lYcjQa92MAHogD6CZ2UsJlJiA="; };
        x86_64-linux = { target = "linux-x64"; hash = "sha256-lR7iruhV8IWVruxiJSJqKY0/6oOj3NZGXAnLzN9+hI8="; };
        aarch64-linux = { target = "linux-aarch64"; hash = "sha256-on/7Y6gxA3WDbg1vZorhf6jY0YuIw3yCHGUzGXOhmjs="; };
      };
    in
    {
      devShells = builtins.mapAttrs
        (system: release:
          let
            pkgs = nixpkgs.legacyPackages.${system};
            bun = pkgs.bun.overrideAttrs {
              version = bunVersion;
              src = pkgs.fetchurl {
                url = "https://github.com/oven-sh/bun/releases/download/bun-v${bunVersion}/bun-${release.target}.zip";
                inherit (release) hash;
              };
            };
          in
          {
            default = pkgs.mkShellNoCC { packages = [ pkgs.go-task bun ]; };
          })
        bunReleases;
    };
}
