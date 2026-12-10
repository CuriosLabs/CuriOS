# Just recipes
# variables
name := 'CuriOS'
owner := 'CuriosLabs'
branch := `git branch --show-current`
platform := 'amd64_intel'
r2_bucket := 'curios-iso'
r2_public_url := 'https://iso.curioslabs.dev'

# Default option list available recipes.
default:
  @just --list

# Build an iso image of the current git branch.
build: lint checks
  #!/usr/bin/env bash
  set -euxo pipefail
  releaseNumber=""
  if [[ "{{branch}}" == testing || "{{branch}}" == unstable || "{{branch}}" == feature* ]]; then
    releaseNumber=$(date --utc "+%Y%m%d.%H%M")
    releaseNumber="unstable-${releaseNumber}"
  else
    if [[ "{{branch}}" != release* ]]; then
      printf "\e[31m Wrong git branch - not a release!\e[0m\n"
      exit 1
    fi
    releaseNumber=$(sed -E "s/release\/(.+)/\1/" <<<"{{branch}}")
  fi
  mkdir -p iso/
  isoFilename="CuriOS_${releaseNumber}_{{platform}}.iso"
  isoFilePath="./iso/${isoFilename}"
  printf "\e[32m Building %s file...\e[0m\n" "${isoFilePath}"
  # Check if iso file already exist
  if [ -f "$isoFilePath" ]; then
    printf "\e[33m ISO file %s already exist.\e[0m\n" "${isoFilePath}"
    exit 1
  fi
  echo "Keep going..."
  # Change some version number in nix file to match $releaseNumber
  sed "s/nixos\.variant_id = \".*/nixos.variant_id = \"${releaseNumber}\";/g" -i ./configuration.nix
  sed "s/version = \".*/version = \"${releaseNumber}\";/g" -i ./pkgs/curios-sources/default.nix
  if [[ "{{branch}}" == release* ]]; then
    if [[ $(git status --porcelain --untracked-files=no | wc -l) -gt 0 ]]; then
      git commit -a -m "Release ${releaseNumber}"
    fi
  fi
  printf "Launch nix-build...\n"
  # On the unstable branch, add/update the "nixos-unstable" channel and force
  # building against it regardless of the host's <nixpkgs> channel.
  NIXPKGS_ARG=""
  if [[ "{{branch}}" == unstable ]]; then
    sudo nix-channel --add https://channels.nixos.org/nixos-unstable nixos-unstable
    sudo nix-channel --update
    NIXPKGS_ARG="-I nixpkgs=channel:nixos-unstable"
  fi
  nix-build '<nixpkgs/nixos>' --show-trace --cores 0 --max-jobs auto -A config.system.build.isoImage -I nixos-config=./iso/iso-installer.nix $NIXPKGS_ARG
  # Save and rename ISO file
  cp ./result/iso/nixos-minimal-*.iso "${isoFilePath}"
  # Resolve the system closure (toplevel) — the SBOM target (the ISO file itself has no store references)
  toplevel=$(nix-build '<nixpkgs/nixos>' --out-link /tmp/curios-toplevel-sbom -A config.system.build.toplevel -I nixos-config=./iso/iso-installer.nix $NIXPKGS_ARG 2>/dev/null | tail -1)
  # Ask before generating the SBOM (skip it for quick VM test builds; `just publish` requires it)
  read -r -p "Generate SBOM for this ISO (CycloneDX + SPDX + CSV)? (Y)es/(N)o: " sbom_yn
  case ${sbom_yn} in
    [Nn]*) printf "Skipping SBOM generation.\n" ;;
    *) just sbom-iso "${isoFilePath}" "${toplevel}" ;;
  esac
  cd ./iso/
  sha256sum "${isoFilename}" >>"${isoFilename}".sha256
  chmod 0444 "${isoFilename}".sha256
  printf "\e[32m Build done...\e[0m\n"

# Cleaning build and test artifacts.
clean:
  rm -rf ./result
  rm -rf ./sbom
  if [ -f http_cache.sqlite ]; then rm http_cache.sqlite; else printf '\e[33m http_cache.sqlite not found!\e[0m\n'; fi
  nix-store --gc

# Launch the ISO curios-install bash script directly. Do NOT complete it! It will really erase your selected disk!
install:
  nix-build -E 'with import <nixpkgs> {}; callPackage ./pkgs/curios-sources/default.nix {}' && nix profile add ./result
  ./curios-install --verbose

# Generate a CycloneDX SBOM for a package name found in the nix store (i.e: opencode-desktop). Saved in ./sbom/.
sbom pkg:
  #!/usr/bin/env bash
  set -euo pipefail
  mkdir -p sbom/
  if [ -L "/run/current-system/sw/bin/{{pkg}}" ]; then
    store_path=$(readlink -f "/run/current-system/sw/bin/{{pkg}}")
  else
    store_path=$(ls -d /nix/store/*-{{pkg}}-*/ 2>/dev/null | grep -Ev '\.(drv|lock|env)/$' | sort -V | tail -1)
  fi
  if [ -z "$store_path" ] || [ ! -e "$store_path" ]; then
    printf "\e[31m Package '{{pkg}}' not found in the nix store (neither /run/current-system/sw/bin nor /nix/store).\e[0m\n"
    exit 1
  fi
  name=$(basename "$store_path")
  printf "Generating SBOM for %s...\n" "$store_path"
  sbomnix \
    --cdx "./sbom/${name}.cdx.json" \
    --spdx "./sbom/${name}.spdx.json" \
    --csv "./sbom/${name}.csv" \
    "$store_path"
  printf "\e[32m SBOM written to ./sbom/${name}.cdx.json\e[0m\n"

# Generate an SLSA v1.0 provenance file for a package name found in the nix store (i.e: opencode-desktop). Saved in ./sbom/.
sbom-provenance pkg:
  #!/usr/bin/env bash
  set -euo pipefail
  mkdir -p sbom/
  if [ -L "/run/current-system/sw/bin/{{pkg}}" ]; then
    store_path=$(dirname "$(dirname "$(readlink -f "/run/current-system/sw/bin/{{pkg}}")")")
  else
    store_path=$(ls -d /nix/store/*-{{pkg}}-*/ 2>/dev/null | grep -Ev '\.(drv|lock|env)/$' | sort -V | tail -1)
  fi
  if [ -z "$store_path" ] || [ ! -e "$store_path" ]; then
    printf "\e[31m Package '{{pkg}}' not found in the nix store (neither /run/current-system/sw/bin nor /nix/store).\e[0m\n"
    exit 1
  fi
  name=$(basename "$store_path")
  printf "Generating provenance for %s...\n" "$store_path"
  provenance --out "./sbom/${name}-provenance.json" "$store_path"
  printf "\e[32m Provenance written to ./sbom/${name}-provenance.json\e[0m\n"

# Generate a CycloneDX SBOM for the whole current NixOS system (/run/current-system). Saved in ./sbom/.
sbom-system:
  #!/usr/bin/env bash
  set -euo pipefail
  mkdir -p sbom/
  system=$(readlink -f /run/current-system)
  printf "Generating SBOM for %s...\n" "$system"
  sbomnix \
    --cdx "./sbom/current-system.cdx.json" \
    --spdx "./sbom/current-system.spdx.json" \
    --csv "./sbom/current-system.csv" \
    "$system"
  printf "\e[32m SBOM written to ./sbom/current-system.cdx.json\e[0m\n"

# Generate an inverse dependency graph (PNG + CSV) matching <pattern> in the current NixOS system. Saved in ./sbom/.
sbom-graph pattern='heif' depth='6':
  #!/usr/bin/env bash
  set -euo pipefail
  mkdir -p sbom/
  system=$(readlink -f /run/current-system)
  printf "Generating inverse dependency graph for '%s'...\n" "{{pattern}}"
  nixgraph --inverse "{{pattern}}" --depth {{depth}} \
    --out "./sbom/{{pattern}}-graph.png" "$system"
  nixgraph --inverse "{{pattern}}" --depth {{depth}} \
    --out "./sbom/{{pattern}}-graph.csv" "$system"
  printf "\e[32m Graphs written to ./sbom/{{pattern}}-graph.png and ./sbom/{{pattern}}-graph.csv\e[0m\n"

# Generate a CycloneDX + SPDX SBOM for the built ISO. Target: the system closure (config.system.build.toplevel), NOT the ISO file itself.
sbom-iso isoFilePath closure='':
  #!/usr/bin/env bash
  set -euo pipefail
  if [ ! -e ./result ]; then
    printf '\e[31m ./result not found! Run just build first.\e[0m\n'
    exit 1
  fi
  isoFilename=$(basename "{{isoFilePath}}")
  closure="{{closure}}"
  if [ -z "$closure" ]; then
    closure=$(readlink -f ./result)
  fi
  printf "Generating SBOM for %s (closure of %s)...\n" "${isoFilename}" "${closure}"
  sbomnix \
    --cdx "./iso/${isoFilename}.sbom.cdx.json" \
    --spdx "./iso/${isoFilename}.sbom.spdx.json" \
    --csv "./iso/${isoFilename}.sbom.csv" \
    "$closure"
  # Checksums use basenames so `sha256sum -c` works from inside ./iso/ too
  cd ./iso/
  sha256sum \
    "${isoFilename}.sbom.cdx.json" \
    "${isoFilename}.sbom.spdx.json" \
    "${isoFilename}.sbom.csv" >"${isoFilename}.sbom.sha256"
  chmod 0444 "${isoFilename}.sbom.sha256"
  printf "\e[32m SBOM written to ./iso/%s.sbom.cdx.json (+ .spdx.json, .csv, .sha256)\e[0m\n" "${isoFilename}"

# Sign the ISO and its SBOM files with OpenSSH (ssh-keygen -Y sign). Secret key: $CURIOS_SIGNING_KEY or ~/.ssh/curios-release-signing.
sign-iso isoFilePath:
  #!/usr/bin/env bash
  set -euo pipefail
  key="${CURIOS_SIGNING_KEY:-$HOME/.ssh/curios-release-signing}"
  if [ ! -f "$key" ]; then
    printf "\e[33m No signing key found (searched \$CURIOS_SIGNING_KEY and ~/.ssh/curios-release-signing) — skipping signatures.\e[0m\n"
    printf 'Generate one with: ssh-keygen -t mldsa44-ed25519 -f ~/.ssh/curios-release-signing -C curios-release-signing\n'
    exit 0
  fi
  # If the key is passphrase-protected, load it into ssh-agent once (prompts for
  # the passphrase a single time) so the signing loop below doesn't re-prompt per file.
  fp=$(ssh-keygen -lf "$key" | awk '{print $2}')
  if ! ssh-add -l 2>/dev/null | grep -qF "$fp"; then
    ssh-add "$key" || printf '\e[33m ssh-add failed — ssh-keygen will prompt per file (or fail if non-interactive).\e[0m\n'
  fi
  isoFilename=$(basename "{{isoFilePath}}")
  for f in \
    "./iso/${isoFilename}" \
    "./iso/${isoFilename}.sbom.cdx.json" \
    "./iso/${isoFilename}.sbom.spdx.json" \
    "./iso/${isoFilename}.sbom.csv" \
    "./iso/${isoFilename}.sbom.sha256"
  do
    if [ -f "$f" ]; then
      ssh-keygen -Y sign -f "$key" -n curios-release "$f"
      printf "Signed %s -> %s.sig\n" "$f" "$f"
    fi
  done

# List the top N components of a built ISO SBOM (CycloneDX), name + version. Usage: just sbom-top iso/CuriOS_...iso 20
sbom-top isoFilePath n='20':
  #!/usr/bin/env bash
  set -euo pipefail
  isoFilename=$(basename "{{isoFilePath}}")
  n="{{n}}"
  cdx="./iso/${isoFilename}.sbom.cdx.json"
  if [ ! -f "$cdx" ]; then
    printf '\e[31m %s not found! Run just build and answer Y to the SBOM prompt first.\e[0m\n' "$cdx"
    exit 1
  fi
  jq -r --argjson n "$n" '[.components[] | "\(.name)\t\(.version // "-")"] | sort | unique | .[0:$n][]' "$cdx"

# Linting Bash scripts and Nix files.
lint:
  @echo 'Linting Nix files...'
  for file in `fd --type f ".nix" .`; do statix check $file; done
  @echo 'Linting Bash files...'
  shellcheck --color=always -f tty -x ./curios-install && echo "shellcheck: SUCCESS"

# Check for known dependencies.
checks: pkg-check-updates
  #!/usr/bin/env bash
  set -euo pipefail
  failed=0
  printf "Checking electron version...\n"
  exists=$(nix eval --impure --expr 'builtins.hasAttr "electron_45" (import <nixpkgs> {})')
  if [[ "$exists" == "true" ]] && ! grep -rq 'electron_45' ./modules/hardened/apparmor.d/; then
    printf "\e[31melectron_45 exists in nixpkgs but is missing from modules/hardened/apparmor.d/. Update the AppArmor profile.\e[0m\n"
    failed=1
  fi
  printf "Checking OpenCADStudio version...\n"
  latest=$(git ls-remote --tags --refs https://github.com/HakanSeven12/OpenCADStudio.git | tail -n1 | cut -d'/' -f3)
  current=$(grep -m1 -oP '^\s*version\s*=\s*"\K[^"]+' ./pkgs/opencadstudio/default.nix)
  if [[ "$latest" != "$current" ]]; then
    printf "\e[31mOpenCADStudio %s is available but pkgs/opencadstudio/default.nix is at %s. Update the package.\e[0m\n" "$latest" "$current"
    failed=1
  fi
  printf "Checking Electrum version...\n"
  latest=$(git ls-remote --tags --refs https://github.com/spesmilo/electrum.git | cut -d'/' -f3 | grep -E '^[0-9]+\.[0-9]+\.[0-9]+$' | sort -V | tail -n1)
  current=$(grep -m1 -oP '^\s*version\s*=\s*"\K[^"]+' ./pkgs/electrum/default.nix)
  if [[ "$latest" != "$current" ]]; then
    printf "\e[31mElectrum %s is available but pkgs/electrum/default.nix is at %s. Update the package.\e[0m\n" "$latest" "$current"
    failed=1
  fi
  printf "\e[33mAlso remember to launch:\e[0m 'just test-unit pkgs-all'\n"
  exit "$failed"

# List all curios options and their current default values for this project.
list-options:
  nixos-option -I nixos-config=./modules/default.nix -r curios

# WARNING! Upgrade a NixOS system current configuration to the current CuriOS git branch.
nixos-upgrade: lint
  #!/usr/bin/env bash
  set -euxo pipefail
  if ! command -v nixos-rebuild >/dev/null; then
    printf "\e[31m Not a Nixos system.\e[0m\n"
    exit 1
  fi
  if ! command -v curios-update >/dev/null; then
    printf "\e[31m curios-update command not found! \e[0m\n"
    exit 1
  fi
  printf "\e[31mCAUTION! This will update your system to branch: {{branch}}.\e[0m\n"
  read -p "Proceed with installation? (Y)es / (N)o / (C)ancel: " yn
  case $yn in
    [Yy]*)
      releaseNumber=""
      if [[ "{{branch}}" == testing || "{{branch}}" == unstable || "{{branch}}" == feature* ]]; then
        releaseNumber=$(date --utc "+%Y%m%d.%H%M")
        releaseNumber="unstable-${releaseNumber}"
      else
        if [[ "{{branch}}" != release* ]]; then
          printf "\e[31m Wrong git branch - not a release!\e[0m\n"
          exit 1
        fi
      releaseNumber=$(sed -E "s/release\/(.+)/\1/" <<<"{{branch}}")
      fi
      # Change some version number in nix file to match $releaseNumber
      sed "s/nixos\.variant_id = \".*/nixos.variant_id = \"${releaseNumber}\";/g" -i ./configuration.nix
      sed "s/version = \".*/version = \"${releaseNumber}\";/g" -i ./pkgs/curios-sources/default.nix

      sudo curios-update --update-module curios.core.source.branch "{{branch}}"
      sudo curios-update --upgrade

      printf "\e[32mDone.\e[0m\n"
      ;;
    [Nn]*) echo "No selected"; exit;;
    [Cc]*) echo "Cancel selected"; exit;;
    *) echo "Invalid input"; exit 1;;
  esac

# Push source to GitHub and publish the release on R2 bucket.
publish: lint
  #!/usr/bin/env bash
  set -euxo pipefail
  gh auth status
  aws s3 ls "s3://{{r2_bucket}}/" >/dev/null
  if [[ "{{branch}}" != release* ]]; then
    printf "\e[31m Wrong git branch - not a release!\e[0m\n"
    exit 1
  else
    releaseNumber=$(sed -E "s/release\/(.+)/\1/" <<<"{{branch}}")
    if git rev-parse "$releaseNumber" >/dev/null 2>&1; then echo "Warning: Tag ${releaseNumber} already exists."; exit 1; fi

    isoFilename="CuriOS_${releaseNumber}_{{platform}}.iso"
    isoFilePath="./iso/${isoFilename}"
    if [ ! -f "$isoFilePath" ]; then
      printf "\e[33m ISO file %s not found! Launch `just build` first.\e[0m\n" "${isoFilePath}"
      exit 1
    fi
    if [ ! -f "${isoFilePath}.sha256" ]; then
      printf "\e[33m Checksum file %s.sha256 not found!\e[0m\n" "${isoFilePath}"
      exit 1
    fi
    if [ ! -f "${isoFilePath}.sbom.sha256" ]; then
      printf '\e[33m SBOM checksum file %s.sbom.sha256 not found! Run just build first.\e[0m\n' "${isoFilePath}"
      exit 1
    fi

    # Sign ISO + SBOM with minisign 2 (SLH-DSA, post-quantum) if a secret key is available
    just sign-iso "${isoFilePath}"

    git push --set-upstream origin "{{branch}}"
    printf "\e[32mUploading ISO + SHA256 to Cloudflare R2...\e[0m\n"
    aws s3 cp "$isoFilePath" "s3://{{r2_bucket}}/${isoFilename}"
    aws s3 cp "${isoFilePath}.sha256" "s3://{{r2_bucket}}/${isoFilename}.sha256"
    if [ -f "${isoFilePath}.sig" ]; then
      aws s3 cp "${isoFilePath}.sig" "s3://{{r2_bucket}}/${isoFilename}.sig"
    fi
    # SBOM files are NOT uploaded to R2 (bucket regularly cleaned / provider may change) — GitHub release assets only.
    # The ISO (~7-8 GB) exceeds GitHub's 2 GB per-asset limit, so it is NOT a release asset: R2 is its only download mirror.
    # aws s3 cp "${isoFilePath}.sbom.cdx.json" "s3://{{r2_bucket}}/${isoFilename}.sbom.cdx.json"
    # aws s3 cp "${isoFilePath}.sbom.spdx.json" "s3://{{r2_bucket}}/${isoFilename}.sbom.spdx.json"
    # aws s3 cp "${isoFilePath}.sbom.csv" "s3://{{r2_bucket}}/${isoFilename}.sbom.csv"
    # aws s3 cp "${isoFilePath}.sbom.sha256" "s3://{{r2_bucket}}/${isoFilename}.sbom.sha256"
    printf "\e[32m Creating GitHub release...\e[0m\n"
    gh release create "$releaseNumber" --target "{{branch}}" --title "$releaseNumber" --prerelease --generate-notes \
      --notes "$(printf '## Download\n\n- ISO: {{r2_public_url}}/%s\n- SHA256: {{r2_public_url}}/%s.sha256\n- Signature: {{r2_public_url}}/%s.sig — see docs/getting-started.md on how to verify.\n\n## SBOM (CRA / supply chain — GitHub release assets only)\n\n- CycloneDX: https://github.com/{{owner}}/CuriOS/releases/download/%s/%s.sbom.cdx.json\n- SPDX: https://github.com/{{owner}}/CuriOS/releases/download/%s/%s.sbom.spdx.json\n- CSV: https://github.com/{{owner}}/CuriOS/releases/download/%s/%s.sbom.csv\n- SHA256: https://github.com/{{owner}}/CuriOS/releases/download/%s/%s.sbom.sha256\n' "${isoFilename}" "${isoFilename}" "${isoFilename}" "$releaseNumber" "${isoFilename}" "$releaseNumber" "${isoFilename}" "$releaseNumber" "${isoFilename}" "$releaseNumber" "${isoFilename}")"
    sigs=()
    for f in "${isoFilePath}.sbom.cdx.json" "${isoFilePath}.sbom.spdx.json" "${isoFilePath}.sbom.csv" "${isoFilePath}.sbom.sha256"; do
      [ -f "${f}.sig" ] && sigs+=("${f}.sig")
    done
    gh release upload "$releaseNumber" \
      "${isoFilePath}.sbom.cdx.json" "${isoFilePath}.sbom.spdx.json" \
      "${isoFilePath}.sbom.csv" "${isoFilePath}.sbom.sha256" ${sigs[@]+"${sigs[@]}"}

    sleep 5
    gh pr create --title "Release ${releaseNumber}" --body "" --base master --assignee "@me"
    printf "\e[32mMerging into stable branch...\e[0m\n"
    git checkout stable
    git merge "{{branch}}" -m "Release ${releaseNumber}"
  fi
  printf "\e[32mDone...\e[0m\n"

# Run all integrations tests sequentially
test-all:
  #!/usr/bin/env bash
  set -euo pipefail
  for file in `fd --type f ".nix" ./tests/`; do statix check $file; done
  if [[ "{{branch}}" == unstable ]]; then
    for file in `fd --type f ".nix" ./tests/`; do NIX_PATH="nixpkgs=channel:nixos-unstable" nix-build $file --show-trace --no-out-link; done
  else
    for file in `fd --type f ".nix" ./tests/`; nix-build $file --show-trace --no-out-link; done
  fi

# Run a single integration test, the target name must match the nix filename in ./tests/ (i.e basics).
test-unit target:
  #!/usr/bin/env bash
  set -euo pipefail
  statix check "./tests/{{target}}.nix"
  if [[ "{{branch}}" == unstable ]]; then
    NIX_PATH="nixpkgs=channel:nixos-unstable" nix-build "./tests/{{target}}.nix" --show-trace --no-out-link
  else
    nix-build "./tests/{{target}}.nix" --show-trace --no-out-link
  fi

# Run the aarch64-linux platform compatibility test. Evaluates all modules with all options enabled and reports x86_64-only packages.
test-aarch64:
  #!/usr/bin/env bash
  set -euo pipefail
  statix check "./tests/platform-aarch64.nix"
  if [[ "{{branch}}" == unstable ]]; then
    NIX_PATH="nixpkgs=channel:nixos-unstable" nix-build "./tests/platform-aarch64.nix" --show-trace --no-out-link
  else
    nix-build "./tests/platform-aarch64.nix" --show-trace --no-out-link
  fi

# Report newer git tags or commits for pkgs/ using fetchFromGitHub. Pass a package directory name to check only that one.
pkg-check-updates pkg='':
  #!/usr/bin/env bash
  set -euo pipefail
  export GIT_TERMINAL_PROMPT=0
  export LC_ALL=C

  if ! command -v git >/dev/null; then
    printf "\e[31mgit is required.\e[0m\n"
    exit 1
  fi

  pkg="{{pkg}}"
  updates=0
  errors=0
  checked=0
  skipped=()
  errfile=$(mktemp)
  trap 'rm -f "$errfile"' EXIT

  trim() {
    local s="$1"
    s="${s#"${s%%[![:space:]]*}"}"
    s="${s%"${s##*[![:space:]]}"}"
    printf '%s' "$s"
  }

  attr() {
    local name="$1"
    local block="$2"
    local value
    value=$(printf '%s\n' "$block" | grep -m1 -oP "^\s*${name}\s*=\s*\K[^;]+" || true)
    trim "$value"
  }

  unquote() {
    local s="$1"
    if [[ "$s" == \"*\" && "$s" == *\" ]]; then
      s="${s:1:${#s}-2}"
    fi
    printf '%s' "$s"
  }

  resolve_pin() {
    local expr version="$2"
    expr=$(trim "$1")
    if [[ "$expr" == \"*\" && "$expr" == *\" ]]; then
      expr=$(unquote "$expr")
      local token='${finalAttrs.version}'
      expr="${expr//"$token"/$version}"
      token='${version}'
      expr="${expr//"$token"/$version}"
      if [[ "$expr" == *'${'* ]]; then
        return 1
      fi
      expr="${expr#refs/tags/}"
      printf '%s' "$expr"
      return 0
    fi
    case "$expr" in
      version|finalAttrs.version)
        if [[ -z "$version" ]]; then
          return 1
        fi
        printf '%s' "$version"
        ;;
      *)
        return 1
        ;;
    esac
  }

  is_commit() {
    local pin="$1"
    if [[ "$pin" =~ ^[0-9a-fA-F]{40}$ ]]; then
      return 0
    fi
    if [[ "$pin" =~ [a-fA-F] && "$pin" =~ ^[0-9a-fA-F]{7,40}$ ]]; then
      return 0
    fi
    return 1
  }

  is_prerelease() {
    local re='[._-](alpha|beta|rc|pre|preview|dev|nightly|snapshot)([._-]|[0-9]|$)'
    [[ "$1" =~ $re ]]
  }

  is_semver() {
    local re='^[vV]?[0-9]+(\.[0-9]+)+'
    [[ "$1" =~ $re ]]
  }

  ver_gt() {
    if [[ "$1" == "$2" ]]; then
      return 1
    fi
    [[ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | tail -1)" == "$1" ]]
  }

  normalize_ver() {
    local v="$1"
    v="${v#v}"
    v="${v#V}"
    printf '%s' "$v"
  }

  fetch_block() {
    awk '
      function count(s, c,    n, i) {
        n = 0
        for (i = 1; i <= length(s); i++)
          if (substr(s, i, 1) == c) n++
        return n
      }
      /fetchFromGitHub[[:space:]]*\{/ && !found { found = 1; depth = 0 }
      found {
        print
        depth += count($0, "{") - count($0, "}")
        if (depth <= 0) exit
      }
    ' "$1"
  }

  # Pick the highest stable tag. Pre-releases are ignored unless force_pre=1
  # or the pinned ref is itself a pre-release.
  latest_tag() {
    local pin="$1"
    local force_pre="$2"
    shift 2
    local include_pre=0 tag norm best="" best_norm="" pin_has_v=0
    if [[ "$force_pre" == 1 ]] || is_prerelease "$pin"; then
      include_pre=1
    fi
    if [[ "$pin" == [vV]* ]]; then
      pin_has_v=1
    fi
    for tag in "$@"; do
      if ! is_semver "$tag"; then
        continue
      fi
      if (( include_pre == 0 )) && is_prerelease "$tag"; then
        continue
      fi
      norm=$(normalize_ver "$tag")
      if [[ -z "$best" ]] || ver_gt "$norm" "$best_norm"; then
        best="$tag"
        best_norm="$norm"
      elif [[ "$norm" == "$best_norm" ]]; then
        if (( pin_has_v == 1 )) && [[ "$tag" == [vV]* && "$best" != [vV]* ]]; then
          best="$tag"
        elif (( pin_has_v == 0 )) && [[ "$tag" != [vV]* && "$best" == [vV]* ]]; then
          best="$tag"
        fi
      fi
    done
    printf '%s' "$best"
  }

  shopt -s nullglob
  if [[ -n "$pkg" ]]; then
    files=("./pkgs/${pkg}/default.nix")
    if [[ ! -f "${files[0]}" ]]; then
      printf "\e[31mPackage '%s' not found in pkgs/.\e[0m\n" "$pkg"
      exit 1
    fi
  else
    files=(./pkgs/*/default.nix)
  fi

  if [[ -n "$pkg" ]] && ! grep -q 'fetchFromGitHub' "${files[0]}"; then
    printf "\e[33m%s does not use fetchFromGitHub.\e[0m\n" "$pkg"
    exit 0
  fi

  printf "Checking fetchFromGitHub packages in pkgs/...\n"
  printf "  %-22s %-36s %-12s %s\n" "PACKAGE" "REPOSITORY" "PIN" "STATUS"

  for file in "${files[@]}"; do
    name=$(basename "$(dirname "$file")")
    if ! grep -q 'fetchFromGitHub' "$file"; then
      skipped+=("$name")
      continue
    fi

    version=$(grep -m1 -oP '^\s*version\s*=\s*"\K[^"]+' "$file" || true)
    block=$(fetch_block "$file")
    owner=$(unquote "$(attr owner "$block")")
    repo=$(unquote "$(attr repo "$block")")
    raw_ref=$(attr tag "$block")
    if [[ -z "$raw_ref" ]]; then
      raw_ref=$(attr rev "$block")
    fi

    if [[ -z "$owner" || -z "$repo" || -z "$raw_ref" ]]; then
      printf "  %-22s %-36s \e[31mcould not parse fetchFromGitHub\e[0m\n" "$name" "${owner}/${repo}"
      errors=$((errors + 1))
      continue
    fi

    if ! pin=$(resolve_pin "$raw_ref" "$version"); then
      printf "  %-22s %-36s \e[31munresolved ref %s\e[0m\n" "$name" "${owner}/${repo}" "$raw_ref"
      errors=$((errors + 1))
      continue
    fi

    url="https://github.com/${owner}/${repo}.git"
    if ! remote=$(git ls-remote --tags --refs "$url" 2>"$errfile"); then
      msg="failed to list tags"
      IFS= read -r errline <"$errfile" || true
      if [[ -n "${errline:-}" ]]; then
        msg="$errline"
      fi
      printf "  %-22s %-36s %-12s \e[31m%s\e[0m\n" "$name" "${owner}/${repo}" "$pin" "$msg"
      errors=$((errors + 1))
      continue
    fi

    tags=()
    shas=()
    if [[ -n "$remote" ]]; then
      while read -r sha tag; do
        if [[ -z "${tag:-}" ]]; then
          continue
        fi
        tags+=("$tag")
        shas+=("$sha")
      done < <(printf '%s\n' "$remote" | awk 'NF >= 2 { sub("refs/tags/", "", $2); print $1, $2 }')
    fi

    # A commit pin that matches a tag is compared as that tag. Otherwise it is
    # compared to the default branch tip: ls-remote cannot prove ancestry.
    if is_commit "$pin"; then
      matched=""
      for i in "${!shas[@]}"; do
        sha="${shas[$i]}"
        tag="${tags[$i]}"
        if [[ "$sha" != "$pin" && "$sha" != "$pin"* ]]; then
          continue
        fi
        if ! is_semver "$tag"; then
          continue
        fi
        if [[ -z "$matched" ]] || ver_gt "$(normalize_ver "$tag")" "$(normalize_ver "$matched")"; then
          matched="$tag"
        fi
      done
      if [[ -z "$matched" ]]; then
        if ! head_sha=$(git ls-remote "$url" HEAD 2>"$errfile" | awk '{print $1}'); then
          printf "  %-22s %-36s %-12s \e[31mfailed to query HEAD\e[0m\n" "$name" "${owner}/${repo}" "$pin"
          errors=$((errors + 1))
          continue
        fi
        checked=$((checked + 1))
        if [[ -n "$head_sha" && ( "$head_sha" == "$pin" || "$head_sha" == "$pin"* ) ]]; then
          printf "  %-22s %-36s %-12s \e[32mup to date\e[0m\n" "$name" "${owner}/${repo}" "$pin"
        else
          printf "  %-22s %-36s %-12s \e[33mtip %s\e[0m\n" "$name" "${owner}/${repo}" "$pin" "${head_sha:0:12}"
          updates=$((updates + 1))
        fi
        continue
      fi
      pin="$matched"
    fi

    checked=$((checked + 1))
    if (( ${#tags[@]} > 0 )); then
      latest=$(latest_tag "$pin" 0 "${tags[@]}")
    else
      latest=""
    fi
    pre_note=""
    if [[ -z "$latest" && ${#tags[@]} -gt 0 ]]; then
      latest=$(latest_tag "$pin" 1 "${tags[@]}")
      if is_prerelease "$latest"; then
        pre_note=" (pre-release)"
      fi
    fi

    if [[ -z "$latest" ]]; then
      printf "  %-22s %-36s %-12s \e[33mno version tags\e[0m\n" "$name" "${owner}/${repo}" "$pin"
      errors=$((errors + 1))
      continue
    fi

    pin_norm=$(normalize_ver "$pin")
    latest_norm=$(normalize_ver "$latest")
    if ver_gt "$latest_norm" "$pin_norm"; then
      printf "  %-22s %-36s %-12s \e[33m-> %s%s\e[0m\n" "$name" "${owner}/${repo}" "$pin" "$latest" "$pre_note"
      updates=$((updates + 1))
    elif ver_gt "$pin_norm" "$latest_norm"; then
      printf "  %-22s %-36s %-12s \e[32mahead of %s\e[0m\n" "$name" "${owner}/${repo}" "$pin" "$latest"
    else
      printf "  %-22s %-36s %-12s \e[32mup to date\e[0m\n" "$name" "${owner}/${repo}" "$pin"
    fi
  done

  printf "\n"
  if (( updates > 0 )); then
    printf "\e[33m%d update(s) found.\e[0m\n" "$updates"
  else
    printf "\e[32mNo updates found.\e[0m\n"
  fi
  if (( errors > 0 )); then
    printf "\e[31m%d error(s).\e[0m\n" "$errors"
  fi
  if (( ${#skipped[@]} > 0 )); then
    printf "Skipped (not fetchFromGitHub): %s\n" "${skipped[*]}"
  fi
  if (( errors > 0 )); then
    exit 1
  fi

# Update version and source hash for a fetchFromGitHub package. Refreshes vendorHash for buildGoModule and cargoHash for rustPlatform.
pkg-update-hash pkg='' version='':
  #!/usr/bin/env bash
  set -euo pipefail

  pkg="{{pkg}}"
  version="{{version}}"
  if [[ -z "$pkg" || ! -f "$pkg" ]]; then
    printf "\e[31mPackage file '%s' not found.\e[0m\n" "$pkg"
    exit 1
  fi
  if [[ -z "$version" ]]; then
    printf "\e[31mVersion is required.\e[0m\n"
    exit 1
  fi
  if ! grep -q 'fetchFromGitHub' "$pkg"; then
    printf "\e[33m%s does not use fetchFromGitHub.\e[0m\n" "$pkg"
    exit 1
  fi

  owner=$(grep -m1 -oP '^\s*owner\s*=\s*"\K[^"]+' "$pkg" || true)
  repo=$(grep -m1 -oP '^\s*repo\s*=\s*"\K[^"]+' "$pkg" || true)
  raw_ref=$(grep -m1 -oP '^\s*(tag|rev)\s*=\s*\K[^;]+' "$pkg" || true)
  raw_ref="${raw_ref#"${raw_ref%%[![:space:]]*}"}"
  raw_ref="${raw_ref%"${raw_ref##*[![:space:]]}"}"
  if [[ -z "$owner" || -z "$repo" || -z "$raw_ref" ]]; then
    printf "\e[31mCould not parse owner/repo/ref from %s.\e[0m\n" "$pkg"
    exit 1
  fi

  ref="$raw_ref"
  if [[ "$ref" == \"*\" && "$ref" == *\" ]]; then
    ref="${ref:1:${#ref}-2}"
    token='${finalAttrs.version}'
    ref="${ref//"$token"/$version}"
    token='${version}'
    ref="${ref//"$token"/$version}"
    ref="${ref#refs/tags/}"
  elif [[ "$ref" == version || "$ref" == finalAttrs.version ]]; then
    ref="$version"
  fi
  if [[ -z "$ref" || "$ref" == *'${'* ]]; then
    printf "\e[31mUnresolved ref %s in %s.\e[0m\n" "$raw_ref" "$pkg"
    exit 1
  fi

  printf "Fetching %s/%s @ %s...\n" "$owner" "$repo" "$ref"
  HASH=$(nix --extra-experimental-features nix-command hash convert --hash-algo sha256 "$(nix-prefetch-url --unpack "https://github.com/${owner}/${repo}/archive/${ref}.tar.gz")")
  printf "HASH: %s\n" "$HASH"

  sed "s/version = \".*/version = \"${version}\";/" -i "$pkg"
  sed "0,/hash = \".*\";/s#hash = \".*\";#hash = \"${HASH}\";#" -i "$pkg"

  if grep -q 'buildGoModule' "$pkg" && grep -q 'vendorHash' "$pkg"; then
    pkg_abs=$(readlink -f "$pkg")
    expr=$(mktemp --suffix=.nix)
    trap 'rm -f "$expr"' EXIT
    printf '%s\n' \
      'let' \
      '  pkgs = import <nixpkgs> {};' \
      'in' \
      "  (pkgs.callPackage ${pkg_abs} {}).goModules.overrideAttrs (_: {" \
      '    outputHash = pkgs.lib.fakeHash;' \
      '  })' >"$expr"
    printf "Fetching vendorHash...\n"
    status=0
    log=$(LC_ALL=C nix-build --no-out-link "$expr" 2>&1) || status=$?
    vendor=$(printf '%s\n' "$log" | awk '
      /go-modules/ { found = 1 }
      found && /got:/ {
        if (match($0, /sha256-[A-Za-z0-9+\/=]+/)) {
          print substr($0, RSTART, RLENGTH)
          exit
        }
      }
    ')
    if [[ -z "$vendor" ]]; then
      printf "\e[31mCould not determine vendorHash.\e[0m\n"
      printf '%s\n' "$log"
      exit 1
    fi
    printf "vendorHash: %s\n" "$vendor"
    sed "0,/vendorHash = \".*\";/s#vendorHash = \".*\";#vendorHash = \"${vendor}\";#" -i "$pkg"
    rm -f "$expr"
  fi

  if grep -qE 'buildRustPackage|rustPlatform' "$pkg" && grep -q 'cargoHash' "$pkg"; then
    pkg_abs=$(readlink -f "$pkg")
    expr=$(mktemp --suffix=.nix)
    trap 'rm -f "$expr"' EXIT
    printf '%s\n' \
      'let' \
      '  pkgs = import <nixpkgs> {};' \
      'in' \
      "  (pkgs.callPackage ${pkg_abs} {}).cargoDeps.vendorStaging.overrideAttrs (_: {" \
      '    outputHash = pkgs.lib.fakeHash;' \
      '  })' >"$expr"
    printf "Fetching cargoHash...\n"
    status=0
    log=$(LC_ALL=C nix-build --no-out-link "$expr" 2>&1) || status=$?
    cargo=$(printf '%s\n' "$log" | awk '
      /vendor-staging/ { found = 1 }
      found && /got:/ {
        if (match($0, /sha256-[A-Za-z0-9+\/=]+/)) {
          print substr($0, RSTART, RLENGTH)
          exit
        }
      }
    ')
    if [[ -z "$cargo" ]]; then
      printf "\e[31mCould not determine cargoHash.\e[0m\n"
      printf '%s\n' "$log"
      exit 1
    fi
    printf "cargoHash: %s\n" "$cargo"
    sed "0,/cargoHash = \".*\";/s#cargoHash = \".*\";#cargoHash = \"${cargo}\";#" -i "$pkg"
  fi

  printf "\e[32mDone.\e[0m\n"

