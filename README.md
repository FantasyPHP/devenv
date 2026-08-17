# fantasyphp/devenv

The shared [devenv](https://devenv.sh) module behind the fantasyphp PHP API
clients — [fantasypros-php](https://github.com/FantasyPHP/fantasypros-php),
[myfantasyleague-php](https://github.com/FantasyPHP/myfantasyleague-php) and
whatever comes next.

Each client used to carry its own copy of the same `devenv.nix`, `pint.json`,
`cliff.toml`, `release.sh` and CI workflow. They live here now, so a change to
the toolchain lands in every client at once instead of being hand-copied into
the next one.

## Usage

Add the input and the import to the client's `devenv.yaml`:

```yaml
# yaml-language-server: $schema=https://devenv.sh/devenv.schema.json
inputs:
  git-hooks:
    url: github:cachix/git-hooks.nix
    inputs:
      nixpkgs:
        follows: nixpkgs
  nixpkgs:
    url: github:cachix/devenv-nixpkgs/rolling
  fantasyphp:
    url: github:FantasyPHP/devenv
imports:
  - fantasyphp
```

> [!IMPORTANT]
> Keep declaring `nixpkgs` and `git-hooks` in the client's own `devenv.yaml`.
> devenv does not resolve a module's inputs transitively, so dropping them
> breaks evaluation.

Then set the client's name in `devenv.nix`:

```nix
{ ... }:
{
  fantasyphp.name = "FantasyPros";
}
```

That is the whole file for a client with nothing special about it. Run
`devenv shell`.

## What you get

| Area       | Contents                                                                        |
| ---------- | ------------------------------------------------------------------------------- |
| PHP        | 8.5 with bcmath, calendar, gd, imagick, zip, pdo_mysql, redis, intl and xdebug    |
| Scripts    | `ci-lint`, `ci-test`, `release`                                                  |
| Git hooks  | `pint` and `rector` on commit, `composer audit` on push                          |
| Agents     | Claude Code and opencode enabled, with MCP servers projected into all three formats |
| Files      | `pint.json` and `cliff.toml` written into the project root                        |

## Options

### `fantasyphp.name`

The client's display name, used for the shell banner. Defaults to
`"fantasyphp"`; every real client should set it.

### `fantasyphp.mcpServers`

MCP servers specific to this client, merged over the shared `devenv` and
`backlog` pair. A client's entry wins on a name collision.

```nix
{ ... }:
{
  fantasyphp.name = "FantasyPros";
  fantasyphp.mcpServers = {
    fantasypros.url = "https://api.fantasypros.com/mcp";
  };
}
```

Give a server either a `command` (plus optional `args`) for stdio, or a `url`
for HTTP. The module projects each entry into the Claude, Codex and opencode
formats, so a server is declared once rather than three times per repo.

### `fantasyphp.php.version` · `fantasyphp.php.extensions`

The PHP version and extension list, defaulting to 8.5 and the list above.
`xdebug` is load-bearing: `ci-test` runs Infection under
`XDEBUG_MODE=coverage`.

### `fantasyphp.managedFiles.enable`

Whether to write `pint.json` and `cliff.toml` into the project root. Defaults
to `true`.

Both are written with `copyMode = "copy"`, so they are real writable files
refreshed on every shell entry rather than store symlinks — Pint and git-cliff
both read them directly. **Clients gitignore them.** The trade is that
`composer fmt` does not work outside `devenv shell`, since `pint.json` will not
be there; these repos already run their CI through `devenv shell ci-lint`, so
that is consistent with how they build.

Set it to `false` for a client that genuinely needs to diverge, and commit its
own copy instead.

## CI

GitHub reads workflows from the committed tree, so CI is the one piece of
shared configuration this module cannot deliver as a generated file. It ships
as a reusable workflow instead. A client commits this and nothing else:

```yaml
name: ci

on:
  push:
    branches:
      - main
  pull_request:
    branches:
      - main

permissions:
  contents: read

jobs:
  ci:
    uses: FantasyPHP/devenv/.github/workflows/php-client.yaml@main
```

`.github/dependabot.yml` stays committed per client. GitHub offers no reuse
mechanism for it and will not read it from a generated file.

## Releasing a client

The `release` script ships from here, so it is on `PATH` inside any client's
shell:

```
release                 # let git-cliff pick the version
release minor           # force a bump level
release 1.4.0           # pin an exact version
release --dry-run       # print the plan and the changelog, then stop
release --yes           # skip the confirmation prompt
```

It refuses to tag from a dirty tree, a non-`main` branch, a branch that has
diverged from origin, or a commit whose CI is not green. The version policy
lives in `cliff.toml`.

## Adding a new client

1. Add the `fantasyphp` input and `imports` to its `devenv.yaml`
2. Set `fantasyphp.name` in its `devenv.nix`
3. Commit the CI caller above and a `.github/dependabot.yml`
4. Gitignore `pint.json` and `cliff.toml`

## Development

The root `devenv.nix` is the shim consumers import, so it holds no
configuration of its own — the module lives in `modules/php-client.nix` and the
static files it delivers live in `files/`.
