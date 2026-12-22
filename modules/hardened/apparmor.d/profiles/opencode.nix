# OpenCode TUI AppArmor profile.
# Profile: opencode
#
# OpenCode is an AI coding agent with arbitrary shell access. The LLM can be
# prompt-injected to exfiltrate secrets. AppArmor is the only real boundary —
# opencode's own tool-level path filtering is trivially bypassed (cp to /tmp,
# symlinks, /proc, alternate paths, etc.).
#
# The profile confines opencode AND all child processes it spawns (bash tool,
# git, language runtimes, etc.) because AppArmor profiles are inherited by
# exec'd children unless they transition to another profile.
#
# secrets-deny blocks SSH keys, cloud credentials, wallets, .env files, .pem
# files, password managers, and crypto keys even if the agent is compromised
# via prompt injection or hallucination.

{ config, lib, pkgs, ... }:

let
  cfg = config.curios.hardened.apparmor-profiles;
  anssi = config.curios.hardened.anssi.reinforced;
  # Must be the exact package installed by modules/desktop-apps/ai.nix
  # (nixpkgs-unstable, not the NixOS channel): the profile paths below are
  # pinned to its store path, so a different opencode build would run
  # unconfined.
  inherit (import ../../../nixpkgs-unstable.nix { inherit config; }) opencode;
in {
  config = lib.mkIf (cfg.enable && anssi.enable && anssi.rule45) {
    security.apparmor.policies = {
      "opencode" = {
        state = cfg.cli.opencode.mode;
        profile = let
          modeFlag = if cfg.cli.opencode.mode == "complain" then
            "flags=(complain, attach_disconnected)"
          else
            "flags=(attach_disconnected)";
        in ''
          abi <abi/4.0>,
          include <tunables/global>

          # OpenCode TUI — AI coding agent with shell access.
          # The profile confines opencode AND all child processes it spawns
          # (bash tool, git, language runtimes, etc.) because AppArmor profiles
          # are inherited by exec'd children unless they transition to another
          # profile. This is the real security boundary that opencode's own
          # tool-level path filtering cannot provide.
          #
          # OpenCode v2 architecture: the TUI (opencode) spawns a background
          # server (.opencode-wrapped serve --service) that manages sessions,
          # handles LLM API calls, and supervises child processes. Both the
          # TUI and the server run under this profile.
          #
          # secrets-deny blocks SSH keys, cloud credentials, wallets, .env files,
          # .pem files, password managers, and crypto keys even if the agent is
          # compromised via prompt injection or hallucination.
          #
          # Read access covers all of $HOME (including hidden dirs) so skills can
          # read arbitrary configs. Write is limited to non-hidden dirs (projects)
          # plus specific opencode/bun directories.

          profile opencode ${opencode}/bin/{opencode,.opencode-wrapped} ${modeFlag} {
            include <abstractions/base>
            include <abstractions/consoles>
            include <abstractions/nameservice>
            include <abstractions/ssl_certs>
            include <abstractions/curios/secrets-deny>
            include <abstractions/curios/dbus-restrict>
            include <abstractions/curios/agents-skills>

            # Nix store: read all, exec binaries, mmap libraries.
            # On NixOS the store is world-readable by design; granting read
            # is not a meaningful security boundary (see abstractions/chromium).
            /nix/store/**                                                          r,
            /nix/store/*/bin/*                                                     rix,
            /nix/store/*/lib{,32,64}/**.so*                                        mr,

            # Package binaries below are pinned to the exact store paths of
            # this system's pkgs, interpolated at eval time (e.g. the opencode
            # package becomes /nix/store/<hash>-opencode-<version>). The profile is
            # regenerated on every rebuild, so these paths always match the
            # installed package versions — no stale /nix/store/*- globs.
            ${opencode}/bin/opencode                                               mrix,

            # NixOS system binaries (symlinks into the store)
            /run/current-system/sw/bin/*                                           rix,
            /run/current-system/sw/share/**                                        r,

            # Shell and coreutils — opencode's bash tool spawns these.
            # They inherit this profile, so secrets-deny applies to them too.
            ${pkgs.bashInteractive}/bin/{sh,bash}                                  rix,
            ${pkgs.coreutils-full}/bin/*                                           rix,
            ${pkgs.coreutils}/bin/*                                                rix,
            ${pkgs.findutils}/bin/*                                                rix,
            ${pkgs.gnugrep}/bin/grep                                               rix,
            ${pkgs.gnused}/bin/sed                                                 rix,
            ${pkgs.gawk}/bin/{awk,gawk}                                            rix,
            ${pkgs.diffutils}/bin/*                                                rix,
            ${pkgs.gzip}/bin/*                                                     rix,
            ${pkgs.gnutar}/bin/*                                                   rix,
            ${pkgs.xz}/bin/*                                                       rix,
            ${pkgs.bzip2}/bin/*                                                    rix,
            ${pkgs.jq}/bin/*                                                       rix,
            ${pkgs.yq}/bin/*                                                       rix,
            ${pkgs.curl}/bin/*                                                     rix,
            ${pkgs.wget}/bin/*                                                     rix,
            ${pkgs.procps}/bin/pgrep                                               rix,

            # Git — ubiquitous in dev workflows. Note: SSH-based git remotes
            # will fail because ~/.ssh/ is denied by secrets-deny. Use HTTPS.
            # libexec/ is needed because git execs its internal helpers
            # (git-remote-https, git-upload-pack, etc.) from libexec/git-core/.
            ${pkgs.git}/bin/*                                                      rix,
            ${pkgs.git}/libexec/**                                                 rix,

            # Language runtimes — opencode may invoke these for project tooling
            # (linting, testing, building). All inherit this profile.
            ${pkgs.nodejs}/bin/*                                                   rix,
            # npm-cli.js lives in lib/node_modules/npm/bin/, not bin/
            ${pkgs.nodejs}/lib/node_modules/npm/bin/*                              rix,
            ${pkgs.bun}/bin/*                                                      rix,
            ${pkgs.python3}/bin/*                                                  rix,
            ${pkgs.rustup}/bin/*                                                   rix,
            ${pkgs.cargo}/bin/*                                                    rix,
            ${pkgs.cargo-c}/bin/*                                                  rix,
            ${pkgs.go}/bin/*                                                       rix,
            ${pkgs.gcc}/bin/*                                                      rix,
            ${pkgs.clang}/bin/*                                                    rix,
            ${pkgs.gnumake}/bin/*                                                  rix,
            ${pkgs.cmake}/bin/*                                                    rix,
            ${pkgs.ninja}/bin/*                                                    rix,

            # Privilege escalation — explicitly denied (defense in depth).
            # Even if accidentally added to the allowlist above, these are
            # blocked. Covers sudo, doas (NixOS alternative), pkexec, su,
            # and setuid wrappers. This prevents an agent from escalating
            # privileges to bypass secrets-deny via root access.
            # On NixOS, binaries live in /nix/store and are symlinked from
            # /run/current-system/sw/bin/ and /run/wrappers/bin/ (setuid).
            deny ${pkgs.sudo}/bin/sudo                            x,
            deny ${pkgs.sudo}/bin/*                               x,
            deny ${pkgs.doas}/bin/doas                            x,
            deny ${pkgs.doas}/bin/*                               x,
            deny /run/wrappers/bin/sudo                           x,
            deny /run/wrappers/bin/doas                           x,
            deny /run/wrappers/bin/pkexec                         x,
            deny /run/wrappers/bin/su                             x,
            deny /run/current-system/sw/bin/sudo                  x,
            deny /run/current-system/sw/bin/doas                  x,
            deny /run/current-system/sw/bin/pkexec                x,
            deny /run/current-system/sw/bin/su                    x,

            # Deliberately NOT allowed: openssh, gpg, aws, gcloud, kubectl,
            # docker, gh — these would attempt to read credentials that
            # secrets-deny blocks, causing confusing failures. If needed,
            # add them here and accept that their config reads will be denied.
            # Note: sudo, doas, pkexec, su are explicitly denied above.
            #
            # Skills, npm, and Brave browser rules are in <abstractions/curios/agents-skills>.

            # Network — LLM API calls, package registries, git over HTTPS.
            # A compromised agent could exfiltrate project source code via
            # the LLM API endpoint, but cannot read local secrets to send.
            network inet stream,
            network inet6 stream,
            network inet dgram,
            network inet6 dgram,
            network netlink raw,

            # Terminal — TUI needs /dev/pts and /dev/tty
            /dev/pts/*                                                             rw,
            /dev/tty                                                               rw,
            /dev/ptmx                                                              rw,

            # OpenCode config, cache, and data.
            # 'l' (link) needed for git hardlinks in snapshot/ (atomic pack writes).
            # 'm' (mmap) needed for cache files and git object access.
            owner @{HOME}/.config/opencode/                                        rwk,
            owner @{HOME}/.config/opencode/**                                      rwk,
            owner @{HOME}/.cache/opencode/                                         rwk,
            owner @{HOME}/.cache/opencode/**                                       rwk,
            # opencode-pty — native PTY helper downloaded at runtime by the
            # opencode server into ~/.cache/opencode/bin/
            owner @{HOME}/.cache/opencode/bin/**                                   rix,
            owner @{HOME}/.local/share/opencode/                                   rwkl,
            owner @{HOME}/.local/share/opencode/**                                 rwklm,

            # OpenCode state (XDG_STATE_HOME) — model cache, history, locks.
            # 'l' (link) and 'm' (mmap) needed for atomic writes and cache files.
            owner @{HOME}/.local/state/opencode/                                   rwk,
            owner @{HOME}/.local/state/opencode/**                                 rwklm,

            # XDG state directory (~/.local/state/) — application state, locks,
            # history. Skills and tools (basecamp, etc.) create lock files here.
            # secrets-deny still blocks keyrings and other secrets.
            owner @{HOME}/.local/state/                                            rwk,
            owner @{HOME}/.local/state/**                                          rwklm,

            # OpenTUI tree-sitter grammars — WASM files for syntax highlighting.
            # OpenCode (Bun runtime) loads these for code blocks in the TUI.
            # 'w' needed because OpenTUI may download/update grammars on first use.
            owner @{HOME}/.local/share/opentui/                                   rwk,
            owner @{HOME}/.local/share/opentui/**                                 rwklm,

            # Bun runtime (~/.bun/) — package cache and binaries.
            # Bun downloads and caches npm packages here.
            owner @{HOME}/.bun/                                                    rwk,
            owner @{HOME}/.bun/**                                                  rwklm,

            # Git user config (not credentials — secrets-deny blocks
            # .git-credentials and ~/.config/git/**).
            owner @{HOME}/.gitconfig                                               r,

            # Home directory listing (path resolution, ~ expansion)
            owner @{HOME}/                                                         r,
            /home/                                                                 r,

            # .config directory listing (needed by various tools to find configs)
            owner @{HOME}/.config/                                                 r,

            # Home directory — read ALL (including hidden dirs for skills/configs),
            # write only non-hidden dirs (projects). This lets skills read arbitrary
            # config files under ~/.config/, ~/.local/, etc. without enumerating
            # every path. secrets-deny still blocks reading ~/.ssh/, ~/.gnupg/,
            # .env, *.pem, id_* keys, *.kdbx, cloud credentials, wallets, etc.
            # Write is restricted to non-hidden dirs to prevent creating backdoors
            # in ~/.ssh/ or modifying ~/.gnupg/.
            owner @{HOME}/**                                                       r,
            owner @{HOME}/[^.]*/                                                   rwk,
            owner @{HOME}/[^.]*/**                                                 rwklm,

            # Temp files — opencode and child processes write here
            /tmp/                                                                  r,
            owner /tmp/                                                            rwk,
            owner /tmp/**                                                          rwklm,

            # System directories — read-only for enumeration and config
            /                                                                      r,
            /etc/                                                                  r,
            /etc/**                                                                r,
            /usr/                                                                  r,
            /var/                                                                  r,
            /run/                                                                  r,

            # Proc — basic process info (no environ, no other PIDs' memory)
            @{PROC}/                                                               r,
            # pgrep/procps open each /proc/<pid>/ directory while iterating.
            @{PROC}/@{pid}/                                                        r,
            @{PROC}/version                                                        r,
            @{PROC}/@{pid}/stat                                                    r,
            @{PROC}/@{pid}/statm                                                   r,
            @{PROC}/@{pid}/status                                                  r,
            @{PROC}/@{pid}/cmdline                                                 r,
            @{PROC}/@{pid}/cgroup                                                  r,
            @{PROC}/@{pid}/loginuid                                                r,
            @{PROC}/@{pid}/mountinfo                                               r,
            # environ of other processes can hold secrets (API keys/tokens in
            # env) — explicitly denied. procps (pgrep) probes it while scanning
            # but works fine without it; the explicit deny also silences the
            # audit log for this known-benign probe.
            deny @{PROC}/@{pid}/environ                                            r,
            @{PROC}/sys/kernel/yama/ptrace_scope                                   r,
            @{PROC}/sys/vm/mmap_min_addr                                           r,
            @{PROC}/sys/vm/nr_hugepages                                            r,

            # Sys — hardware info (CPU, devices, memory settings, cgroup limits)
            @{sys}/                                                                r,
            @{sys}/devices/system/cpu/**                                           r,
            @{sys}/kernel/mm/transparent_hugepage/enabled                          r,
            # cgroup v2 — resource limits read by runtimes (Node, Bun, nix, etc.)
            # for CPU/memory monitoring and container awareness.
            @{sys}/fs/cgroup/**                                                    r,

            # D-Bus — access is restricted by <abstractions/curios/dbus-restrict>.
            # Benign services (notifications, portals, power) are allowed;
            # secret/keyring services (org.freedesktop.secrets, kwalletd) are denied.

            # Signals — OpenCode v2 server/wrapper needs to manage processes.
            # The server (.opencode-wrapped serve --service) sends SIGTERM/SIGKILL
            # to clean up child processes. Some children may be unconfined
            # (e.g., started before confinement or system processes).
            # Allow sending lifecycle signals to unconfined peers, and full
            # signal exchange between opencode processes (TUI <-> server).
            signal (send) set=(term, kill, hup, int, quit) peer=unconfined,
            signal (receive) peer=unconfined,
            signal (send, receive) peer=opencode,

            # UNIX domain sockets — TUI <-> server IPC (v2 architecture).
            # The server listens on a socket in ~/.local/state/opencode/ or /tmp/.
            unix (create, connect, send, receive) type=stream,

            # Silencer
            deny /etc/opt/                                                         w,

            include if exists <local/opencode>
          }
        '';
      };
    };
  };
}
