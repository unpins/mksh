{
  description = "mksh (the MirBSD Korn Shell) as a single self-contained binary";

  nixConfig = {
    extra-substituters = [ "https://unpins.cachix.org" ];
    extra-trusted-public-keys = [ "unpins.cachix.org-1:DDaShjbZ8VvcqxeTcAU3kV9vxZQBlyb7V/uLBHfTynI=" ];
  };

  inputs.unpins-lib.url = "github:unpins/nix-lib";

  # mksh (the MirBSD Korn Shell) as a single self-contained static binary,
  # built by the engine from stock pkgsStatic.mksh plus its test suite.
  # mksh has its own line editor and no message catalogs or data tree, so
  # nothing needs embedding beyond the man page. The sample mkshrc nixpkgs
  # installs is not needed at runtime and is not shipped. Windows goes through
  # Cosmopolitan with a patch and a flag (see cosmo.nix).
  #
  # Targets:
  #   - Linux (static-musl, every arch).
  #   - macOS (Mach-O, libSystem-only).
  #   - Windows (single PE .exe, built via Cosmopolitan): see cosmo.nix.
  outputs = { self, unpins-lib }:
    unpins-lib.lib.mkStandaloneFlake {
      inherit self;
      name = "mksh";

      # Build via the unpin-llvm engine + emit a bitcode multicall module.
      engine = "unpin-llvm";
      multicall = {
        programs = [{ name = "mksh"; }];
      };
      license = "MirOS";

      # mksh has -c; exercise the interpreter and a builtin to confirm argv
      # parsing on every ABI (incl. the cosmo PE).
      smoke = [ "-c" "echo unpins-smoke-ok" ];
      smokePattern = "unpins-smoke-ok";

      windowsBuild = import ./cosmo.nix { inherit unpins-lib; };

      build = pkgs: pkgs.pkgsStatic.mksh.overrideAttrs (old: {
        doCheck = pkgs.stdenv.buildPlatform.canExecute pkgs.stdenv.hostPlatform;
        nativeCheckInputs = (old.nativeCheckInputs or [ ]) ++ [ pkgs.buildPackages.perl ];
        # Upstream's suite; `regress:no-ctty` skips the tests that need a
        # controlling terminal, which the build sandbox has none of.
        checkPhase = ''
          runHook preCheck
          HOME=$TMPDIR ./test.sh -v -C regress:no-ctty
          runHook postCheck
        '';
      });
    };
}
