{ ... }:

# The shim consumers import. `imports: - fantasyphp` in a client's devenv.yaml
# resolves to this file, so it stays a bare re-export of the module and holds
# no configuration of its own.
{
  imports = [ ./modules/php-client.nix ];
}
