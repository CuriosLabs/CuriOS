# Getting Started with Curi*OS*

This guide will help you get started with installing and using Curi*OS*.

## Prerequisites

- A machine capable of running NixOS. Any modern Intel or AMD x86-64/AMD64 CPU
  with a UEFI boot system should suffice, and any motherboard sold within the
  last 10-15 years should be compatible. A machine with at least 8Gb of RAM and
  an SSD is recommended.
- Basic understanding of [NixOS](https://wiki.nixos.org/wiki/NixOS_Wiki) concepts
  is a plus.
- A USB stick to burn the Curi*OS* ISO on. You can use the [Balena Etcher](https://etcher.balena.io/#download-etcher)
  program if you are on a Windows machine, or on a Linux machine you can use
  [caligula](https://github.com/ifd3f/caligula) or the command `dd`.
- An internet connection will be required during the installation. It is
  recommended to use an Ethernet cable for this operation. If you can only use
  Wi-Fi, please note that the ISO does not include `NetworkManager`; therefore,
  you will have to manually set up the connection with [nmtui](https://man.archlinux.org/man/nmtui.1).
- Since 26.11, Curi*OS* supports **Secure Boot and TPM2 measured boot**
  (lanzaboote) out of the box — no need to disable them in the UEFI menu. See
  [Security, YubiKey and FIDO2 configuration](security.md) for details.

## Dual Booting with Windows

If you intend to use Curi*OS* alongside Windows, it is strongly recommended to
install each operating system on a **separate disk (SSD/NVMe)**. Dual-booting on
a single disk is not recommended and **WILL** lead to bootloader complications.

To switch between operating systems, you should use your motherboard's UEFI boot
menu at startup. This is typically accessed by pressing a shortcut key like **F8**,
**F11**, or **F12** (or sometimes **F2**) depending on your manufacturer.

During the Curi*OS* installation, the installer will list all detected disks and
ask you to choose the target for the installation. **Ensure** you select the empty
or dedicated disk and **NOT** the one containing your Windows installation.

## Installation

The primary method for installing Curi*OS* is by using a bootable ISO image.

> [!WARNING]
> The installation script will **FORMAT** your disk!!! Back up your data beforehand.

1. **Download the ISO**: find the latest version on
   [GitHub Releases](https://github.com/CuriosLabs/CuriOS/releases), then
   download it from `https://iso.curioslabs.dev/`.

   ```bash
   wget https://iso.curioslabs.dev/CuriOS_26.11_amd64_intel.iso
   ```

   Download and check the ISO checksum:

   ```bash
   wget https://iso.curioslabs.dev/CuriOS_26.11_amd64_intel.iso.sha256
   sha256sum --check CuriOS_*.iso.sha256
   ```

   Download and **verify the ISO signature** (OpenSSH `ssh-keygen -Y`, signed
   with the post-quantum hybrid key `mldsa44-ed25519` — requires OpenSSH ≥ 10.6,
   check with `ssh -V`):

   ```bash
   wget https://iso.curioslabs.dev/CuriOS_26.11_amd64_intel.iso.sig
   # Fetch the trust anchor from the GitHub repository, NOT from the download mirror
   wget https://raw.githubusercontent.com/CuriosLabs/CuriOS/master/allowed_signers
   ssh-keygen -Y verify -f allowed_signers -I curios-release -n curios-release \
     -s CuriOS_26.11_amd64_intel.iso.sig < CuriOS_26.11_amd64_intel.iso
   ```

   Expected output:
   `Good "curios-release" signature for curios-release with MLDSA44-ED25519 key SHA256:...`

   > [!IMPORTANT]
   > Always fetch `allowed_signers` (which embeds the release public key) from the
   > GitHub repository — `raw.githubusercontent.com/CuriosLabs/CuriOS/master/allowed_signers` —
   > or copy it from an already-installed Curi*OS* system, never from
   > `iso.curioslabs.dev`: otherwise a compromised mirror could swap the signing
   > key along with the ISO. To check the key out-of-band, compare the fingerprint
   > published by CuriosLabs with `ssh-keygen -lf allowed_signers`.
   > The SHA256 check alone only proves integrity against accidental corruption,
   > the signature proves authenticity (it comes from the CuriosLabs release key).
   > Release SBOMs (CycloneDX/SPDX) are on the GitHub release assets and are
   > signed the same way (`<file>.sbom.cdx.json.sig`).

2. **Flash the ISO**: You can flash it to a USB drive using tools like [Etcher](https://etcher.balena.io/#download-etcher)
   OR on Linux you can try with `caligula`:

   ```bash
   caligula burn -s $(cat ./CuriOS_26.11_amd64_intel.iso.sha256)
   ```

   OR with `dd`:

   ```bash
   # First step is to find your USB disk path with `fdisk`; it will probably
   # be `/dev/sda` or `/dev/sdb`.
   # Be sure that the model and size descritption match your USB key.
   sudo fdisk -l
   ```

   ```bash
   # And then to copy the ISO to the USB, `/dev/sda` in below case, adjust accordingly.
   sudo dd if=CuriOS_26.11_amd64_intel.iso of=/dev/sda bs=10MB oflag=dsync status=progress
   ```

3. **Boot from USB**: Boot your machine from the USB drive. You will probably
   need to hit the F8 or F12 key during your computer's startup; refer to your
   motherboard manufacturer's instructions.
   ![CuriOS installation boot](https://github.com/CuriosLabs/CuriOS/blob/master/img/Install_dialog_0.png?raw=true "CuriOS installation boot")
4. **Run the installer**: The installer should start automatically, or use the
   `sudo curios-install` script provided in the live environment.
   ![CuriOS installation auto-start](https://github.com/CuriosLabs/CuriOS/blob/master/img/Install_dialog_0b.png?raw=true "CuriOS installation start")
5. **Follow on-screen instructions**: Use the Up/Down arrow keys to move the cursor,
   the Space bar to select, Enter to validate your choice, and Tab to move between
   forms and buttons.
   ![CuriOS installation - language selection ](https://github.com/CuriosLabs/CuriOS/blob/master/img/Install2_0.png?raw=true "CuriOS installation language selection")
   ![CuriOS installation - user password](https://github.com/CuriosLabs/CuriOS/blob/master/img/Install2_1.png?raw=true "CuriOS installation user password")
   GPU hardware (Nvidia, AMD) will be automatically detected and installed. Once
   the installation is finished, you will be invited to reboot. Do not forget to
   remove the USB stick once your computer has restarted.

For more advanced configurations and troubleshooting, please refer to the
[NixOS documentation](https://nixos.org/manual/nixos/stable/) and [NixOS Wiki](https://nixos.wiki/wiki/Main_Page).

---
**Next**: After installation, you can now [explore the Curi*OS* system](first-steps.md).

**Back**: [index](index.md).
