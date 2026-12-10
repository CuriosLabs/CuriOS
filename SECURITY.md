# Security Policy

## Reporting a Vulnerability

**Please do NOT open a public GitHub issue for security vulnerabilities.**

Report vulnerabilities privately through one of:

- GitHub Private Vulnerability Reporting:
  <https://github.com/CuriosLabs/CuriOS/security/advisories/new>
- Email: <security@curioslabs.dev>

### What to include

- A description of the vulnerability and its potential impact.
- Affected CuriOS version(s) / git branch(es) and configuration (relevant
  `modules.json` / `settings.nix` options if applicable).
- Reproduction steps, logs, or a proof of concept.
- If the vulnerability is already being exploited in the wild, say so
  explicitly — this triggers our EU CRA reporting process (see below).

### What to expect

- **Acknowledgement** within 72 hours.
- **Triage and initial assessment** within 7 days, including whether the issue
  is accepted, rejected, or needs more information.
- **Coordinated disclosure**: we work with you on a fix and a disclosure date.
  We aim to publish a fix and a security advisory (with CVE request when
  applicable) before or at public disclosure.
- You will be credited in the advisory unless you prefer otherwise.

## Supported Versions

Security fixes are provided for:

| Branch | Supported |
| :--- | :--- |
| `stable` and latest `release/*` | ✅ security updates |
| `testing` / `unstable` / `feature/*` | ⚠️ best effort |

Older releases are end-of-life; please upgrade via `curios-update`.

## EU Cyber Resilience Act (CRA) Status

CuriOS is free and open-source software (GPLv3) distributed **free of charge
and not monetised**. Under [Regulation (EU) 2024/2847](https://eur-lex.europa.eu/eli/reg/2024/2847/oj)
(the Cyber Resilience Act), such software is **not "placed on the market" in the
course of a commercial activity** (recital 18), so the CuriOS community project
is **not a "manufacturer"** under the CRA and does not affix the CE marking.

CuriosLabs, as a legal person providing sustained support for this FOSS which is
intended for commercial activities (e.g. integration into commercial products by
downstream vendors), may act as an **open-source software steward**
(Art. 3(14) and Art. 24 CRA). Stewards have tailored obligations — a documented
cybersecurity policy (this file), cooperation with market-surveillance
authorities, and reporting of actively exploited vulnerabilities and severe
incidents from 11 December 2027 — and are **exempt from administrative fines**
(Art. 64(10) CRA).

This status would change if CuriOS were sold, if security updates were paywalled,
or if a substantially modified, rebranded version were shipped commercially — in
which case that version's publisher becomes the "manufacturer". See
[docs/cra-compliance.md](docs/cra-compliance.md) for the full analysis.

### CRA reporting process (ENISA Single Reporting Platform)

If we become aware of an **actively exploited vulnerability** or a **severe
incident** impacting the security of CuriOS, we will report through the
[CRA Single Reporting Platform (SRP)](https://www.enisa.europa.eu/topics/product-security/vulnerability-services/eu-incident-response-and-cyber-crisis-management/single-reporting-platform-srp)
operated by ENISA:

- **Early warning**: within 24 hours of becoming aware.
- **Notification**: within 72 hours (general information + initial assessment).
- **Final report**: within 14 days after a fix is available (actively exploited
  vulnerability) or within 1 month (severe incident).

Other vulnerabilities can be reported voluntarily under Art. 15 CRA.

## Security Practices

- **Reproducible, declarative builds**: the whole system is built from Nix
  expressions pinned in this repository; each ISO is published with a SHA256
  checksum (`<iso>.sha256`).
- **Release signing (post-quantum)**: ISOs and SBOMs are signed with OpenSSH
  (`ssh-keygen -Y sign`) using a dedicated `mldsa44-ed25519` key (ML-DSA-44 +
  Ed25519 hybrid, FIPS 204 — resistant to quantum computers, OpenSSH ≥ 10.6).
  Same mechanism as the SSH commit signature verification in `curios-update`.
  Only `allowed_signers` (which embeds the release public key) is committed at
  the repo root. **Always verify before installing**:
  `ssh-keygen -Y verify -f allowed_signers -I curios-release -n curios-release -s CuriOS_<version>_amd64_intel.iso.sig < CuriOS_<version>_amd64_intel.iso`
- **SBOM**: a CycloneDX/SPDX Software Bill of Materials can be generated for any
  installed system with `just sbom-system` (see `docs/cra-compliance.md`).
- **Supply-chain hygiene**: MFA and branch protection on the GitHub
  organisation, mandatory PR review, pinned `fetchFromGitHub` sources with
  hashes in `pkgs/`, `just pkg-check-updates` to track upstream versions.
- **System hardening**: Secure Boot (lanzaboote), TPM2 measured boot, kernel
  hardening, AppArmor profiles — see `modules/security.nix`, `modules/hardened/`
  and [docs/security.md](docs/security.md).

## Scope

Out of scope for this policy: vulnerabilities in third-party upstream packages
(report them to the upstream project — we will help coordinate), social
engineering, physical attacks, and denial-of-service against GitHub's
infrastructure.
