{
  description = "Shared devenv module for the fantasyphp PHP API clients";

  inputs = {
    nixpkgs.url = "github:cachix/devenv-nixpkgs/rolling";
  };

  outputs =
    { ... }:
    {
      # For flake-native consumers. The primary distribution path is a
      # devenv.yaml import (see the README).
      devenvModules.default = ./modules/php-client.nix;
    };
}
