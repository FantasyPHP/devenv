{
  pkgs,
  lib,
  config,
  ...
}:

let
  cfg = config.fantasyphp;

  # The servers every client gets. A client adds its own through
  # `fantasyphp.mcpServers`, which wins on a name collision.
  sharedMcpServers = {
    devenv = {
      command = "devenv";
      args = [ "mcp" ];
    };
    backlog = {
      command = "backlog";
      args = [
        "mcp"
        "start"
      ];
    };
  };

  mcpServers = sharedMcpServers // cfg.mcpServers;

  # One server definition, projected into the three formats the agents want.
  # A server is stdio when it carries a `command` and HTTP when it carries a
  # `url`, which is the only distinction any of the three formats needs.
  claudeMcpServers = builtins.mapAttrs (
    _name: server:
    server
    // {
      type = if server ? command then "stdio" else "http";
    }
  ) mcpServers;

  opencodeMcpServers = builtins.mapAttrs (
    _name: server:
    if server ? command then
      {
        type = "local";
        command = [ server.command ] ++ (server.args or [ ]);
      }
    else
      {
        type = "remote";
        inherit (server) url;
      }
  ) mcpServers;
in
{
  options.fantasyphp = {
    name = lib.mkOption {
      type = lib.types.str;
      default = "fantasyphp";
      example = "FantasyPros";
      description = ''
        The client's display name, used for the shell banner.

        This is the only thing a minimal consumer has to set. It carries a
        default so that this repository's own `devenv shell` still evaluates —
        the root `devenv.nix` is the shim consumers import, so it cannot hold
        repo-local configuration of its own.
      '';
    };

    mcpServers = lib.mkOption {
      type = lib.types.attrsOf (lib.types.attrsOf lib.types.anything);
      default = { };
      example = lib.literalExpression ''
        {
          fantasypros.url = "https://api.fantasypros.com/mcp";
        }
      '';
      description = ''
        MCP servers specific to this client, merged over the shared set
        (`devenv` and `backlog`). A client's entry wins on a name collision.

        Give a server either a `command` (plus optional `args`) for stdio, or a
        `url` for HTTP. The module projects each entry into the Claude, Codex
        and opencode formats, so a server is declared once here rather than
        three times per repo.
      '';
    };

    php = {
      version = lib.mkOption {
        type = lib.types.str;
        default = "8.5";
        description = "The PHP version every client builds against.";
      };

      extensions = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [
          "bcmath"
          "calendar"
          "gd"
          "imagick"
          "zip"
          "pdo_mysql"
          "redis"
          "intl"
          "xdebug"
        ];
        description = ''
          The PHP extensions every client gets. `xdebug` is load-bearing:
          `ci-test` runs Infection under `XDEBUG_MODE=coverage`.
        '';
      };
    };

    managedFiles.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Whether to write `pint.json` and `cliff.toml` into the project root.

        These are identical across every client, so the module owns them and
        the clients gitignore them. Both are written with `copyMode = "copy"`,
        so they are real writable files refreshed on every shell entry rather
        than store symlinks — Pint and git-cliff both read them directly.

        Turn this off for a client that genuinely needs to diverge, and commit
        its own copy instead.
      '';
    };
  };

  config = {
    packages = [
      pkgs.figlet
      pkgs.git-cliff
    ];

    scripts = {
      ci-lint.exec = ''
        set -euo pipefail
        composer fmt:check
        composer refactor:check
        composer lint
        composer test:arch
      '';

      ci-test.exec = ''
        set -euo pipefail
        composer test
        composer test:mutate
      '';

      # readFile rather than an inline string: the script is full of `${...}`
      # shell expansions, which Nix would try to interpolate itself.
      release.exec = builtins.readFile ../files/release.sh;
    };

    files = lib.mkMerge [
      { ".codex/config.toml".toml.mcp_servers = mcpServers; }

      (lib.mkIf cfg.managedFiles.enable {
        "pint.json" = {
          source = ../files/pint.json;
          copyMode = "copy";
        };

        "cliff.toml" = {
          source = ../files/cliff.toml;
          copyMode = "copy";
        };
      })
    ];

    claude.code.enable = true;
    claude.code.mcpServers = claudeMcpServers;

    opencode.enable = true;
    opencode.mcp = opencodeMcpServers;

    languages.php = {
      enable = true;
      inherit (cfg.php) version extensions;
    };

    git-hooks.hooks = {
      pint = {
        enable = true;
        name = "pint";
        entry = "composer fmt";
        files = "\\.php$";
        language = "system";
        pass_filenames = false;
      };
      rector = {
        enable = true;
        name = "rector";
        entry = "composer refactor";
        files = "\\.php$";
        language = "system";
        pass_filenames = false;
      };
      composer-audit = {
        enable = true;
        name = "composer packages audit";
        entry = "composer audit";
        language = "system";
        pass_filenames = false;
        stages = [ "pre-push" ];
      };
    };

    enterShell = ''
      # vendor/autoload.php rather than vendor/: a partial install leaves the
      # directory in place without an autoloader, and a directory check calls
      # that healthy. myfantasyleague sat in exactly that state, with rector
      # and phpunit both failing on every run and the shell never repairing it.
      if [ ! -f vendor/autoload.php ]; then composer install; fi

      figlet "${cfg.name}"
    '';
  };
}
