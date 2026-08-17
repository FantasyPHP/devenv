{
  description = "Shared devenv module for the fantasyphp PHP API clients";

  inputs = {
    nixpkgs.url = "github:cachix/devenv-nixpkgs/rolling";
  };

  outputs = _: {
    devenvModules.default = ./modules/php-client.nix;
  };
}
