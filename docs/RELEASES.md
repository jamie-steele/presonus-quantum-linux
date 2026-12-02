# Experimental RFC releases

Release channels now follow [dev -> staging -> master](RELEASE_CHANNELS.md).
Staging uses the opt-in `experimental` APT suite; promoted master packages use
`stable`. The driver remains an unmerged RFC in both channels.

The main driver is Nicholas Johnson's `snd-quantum` RFC. Source bundles contain
that GPL-2.0 driver unchanged, a DKMS build wrapper, our 48 kHz UCM profile, and
WirePlumber 0.4/0.5 policy. The release manifest identifies the exact mailing-list
messages, patch hashes, reconstructed source hash, and packaging commit.

## Native packages

The native-package workflow adds `quantum-dkms` DEB and RPM assets to an existing
RFC release after install/upgrade/removal tests. These are **source/DKMS packages**,
not precompiled kernel modules. Native packages currently target **x86_64 only**:
Ubuntu 22.04/24.04, Debian 12/13, Fedora 43/44/45, and openSUSE Tumbleweed.
Arch continues to use the source installer below. No live host installation is
implied by these checks.

### Distribution compatibility

| System | Package path | Compatibility boundary |
| --- | --- | --- |
| Ubuntu 22.04 / 24.04 | Signed APT or DEB | Native lifecycle, stock dependencies and UCM parsing are release gates. |
| Pop!_OS 22.04 / 24.04 | Same APT feed / DEB | Ubuntu-base coverage; System76 kernels, boot hooks and desktop sessions require separate validation. |
| Linux Mint 21.x / 22.x | Same APT feed / DEB | Ubuntu 22.04 / 24.04 base coverage, not a claim of Mint desktop or hardware acceptance. |
| Debian 12 / 13 | Same APT feed / DEB | Native lifecycle, stock dependencies and UCM parsing are release gates. |
| Fedora 43 / 44 / 45 | `.fc43.x86_64.rpm` | One RPM; Fedora-specific dependencies and native lifecycle checks on each. |
| openSUSE Tumbleweed | `.suse.x86_64.rpm` | SUSE-specific dependencies and native lifecycle checks. |
| Arch Linux | Source/DKMS archive | Rolling kernel build, source install/remove and staged audio checks; no native Arch package yet. |

[Mint 21](https://www.linuxmint.com/rel_vanessa_cinnamon.php) and
[Mint 22](https://www.linuxmint.com/rel_wilma_cinnamon.php) document their Ubuntu
bases. Derivatives can override packages, kernels and session managers, so a base
container test is not a full derivative test. Other releases and architectures
are not covered by this matrix.

Packaging revision **2** fixes the revision-1 `dkms (>= 3)` dependency that blocked
Pop!_OS 22.04. The DEB accepts the stock Jammy DKMS 2.8.7 and retains support for
DKMS 3. Its desktop profile uses UCM Syntax 4 without newer macros, compatible
with Jammy's ALSA parser while preserving the same 13 stereo outputs and 26 mono
inputs. Do not force dependencies or replace your distro's DKMS to install an
older Quantum package. Revision 2 is published and was verified through the live
signed APT feed from a fresh Jammy container on 2026-09-27.

Desktop integration targets **PipeWire with WirePlumber 0.4 or 0.5**. Our package
scripts do not restart or reconfigure a user's audio session, but distro package
dependencies/recommendations can propose audio-server changes. The APT commands
below disable optional recommendations and refuse removals; review the proposed
transaction before accepting. On an older Mint/Ubuntu desktop, inspect `pactl info` and follow the
distro's supported audio-session setup before expecting the WirePlumber policy
to apply. Direct ALSA support and desktop endpoint discovery are separate checks.

The pending native package revision also addresses [issue #35](https://github.com/jamie-steele/presonus-quantum-linux/issues/35):
policy templates live outside WirePlumber's configuration search paths, and only
the rule matching the installed version is linked into place. DEB and RPM file
triggers reselect the rule on WirePlumber upgrades without rebuilding the driver
or restarting audio. This removes the obsolete-Lua startup warning on 0.5; it
does not establish a fix for the slowdown reported in issue #33. The selector
preserves unexpected custom rules for review; DEB pre-unpack backups also retain
existing package-owned policy files before upgrades replace them.

Install headers matching your distro's exact kernel, including Pop!_OS or HWE
kernels. Keep Secure Boot enrollment and custom backend/module-load rules under
local control. Never disable package signature checks to work around another
repository's GPG warning.

Download the package for your distro and its `native-<revision>-SHA256SUMS` from
the same release. Verify your selected file with `sha256sum` against its entry;
`sha256sum --ignore-missing -c native-<revision>-SHA256SUMS` checks downloaded assets.
The revision suffix is independent of the RFC: packaging fixes increase `-1` to
`-2` without claiming a new upstream submission. DKMS uses that full version too.
The driver source comes unchanged from the verified source archive. Native audio
profiles come from the packaging commit, allowing compatibility fixes without
replacing an immutable source release. `native-<revision>-manifest.json` records
their SHA-256 hashes as well as the original RFC provenance and packaging commit.

Install headers for the kernel you will boot before installing the package:

```bash
# Ubuntu / Debian: then use the exact downloaded filename in place of <version>.
sudo apt install linux-headers-$(uname -r)
sudo apt install --no-install-recommends --no-remove ./quantum-dkms_<version>_amd64.deb

# Fedora 43 / 44 / 45 (the same .fc43 RPM):
sudo dnf install kernel-devel-$(uname -r)
sudo dnf install ./quantum-dkms-<version>.fc43.x86_64.rpm

# openSUSE Tumbleweed (default kernel):
sudo zypper install kernel-default-devel
sudo zypper install ./quantum-dkms-<version>.suse.x86_64.rpm
```

The package manager installs runtime/build dependencies. RPM files are currently
unsigned standalone release assets, not a signed RPM repository; verify the
release checksum and review any local-package trust prompt. Do not disable your
system's repository signature checks. Alternate kernels require matching headers.
Fedora 45 ships RPM 6.1, whose default `_pkgverify_level all` makes plain
`rpm -i` refuse these unsigned files; install them with
`dnf install ./<file>.rpm` as shown above, which reports
`skipped OpenPGP checks` for the local package. Fedora 44 and 45 checks cover
only packages built after those releases joined the test matrix.

Native scripts build for installed kernels with usable headers, refresh module
indexes and existing boot images, and never load/unload modules or restart audio.
A missing header tree fails configuration. On Debian/Ubuntu install the headers
and run `sudo dpkg --configure quantum-dkms`; on RPM systems inspect scriptlet
errors, install headers, and reinstall the package. Reboot when ready and verify
`lspci -nnk` reports `snd_quantum`. Secure Boot still requires your distro's DKMS
key enrollment. Installation success alone is not boot or audio acceptance.

### Quantum endpoint buffering correction in revision 5

Native revision 5 fixes the WirePlumber 0.4/0.5 buffering rules, which matched
older PCM-derived endpoint names but missed ACP's UCM device names such as
`HiFi__Speaker__sink` and `HiFi__LineInput5__source`. Each rule now checks the
Quantum driver and HiFi direction, covering both naming layouts and both driver
backends without changing other cards. Playback requests 128-frame periods,
four periods per buffer, and 256 frames of headroom; capture retains 128/four
without additional headroom. The kernel RFC and UCM routing are unchanged.

This corrects policy selection; it is not a confirmed fix for the silence or
periodic buzzing reported after device discovery recovered in issue #33.
The reporter's forced 1024-frame PipeWire graph quantum is a separate variable.
Package installation does not restart audio. The corrected policy applies after
WirePlumber next starts. User-level Quantum policy overrides are preserved and
can shadow the packaged correction; compare any such override before testing.
Unmodified policies left by the published source installer are recognized by
their exact hashes and migrated to the corrected packaged rule. Edited policies
remain protected, and DEB pre-installation backups retain the previous files.

Revision 5 publication and signed-APT delivery must be verified before asking
users to upgrade. Offline matching checks do not establish audible acceptance.

### Packaged discovery correction in revision 4

Native revision 4 includes a compiled, private PipeWire ACP plugin to address
the exponential UCM profile search reproduced for issue #33. The build applies
the PipeWire patch and includes the resulting library, its mixer data and
corresponding sources. WirePlumber's package-owned user-service drop-in selects
it after the next login/reboot. Quantum PCI IDs use the corrected ACP code;
other devices and factories continue through the distro plugin. Distro
PipeWire files are not overwritten. See [the implementation and reproduction
notes](../packaging/pipewire/README.md).

Install/upgrade/removal does not restart audio. Reboot when ready so the user
manager reloads the service configuration and processes stop using the previous
library mappings. Custom WirePlumber units or SPA plugin paths need separate
review. This integration is included in native DEB/RPM packages; the standalone
source installer does not install the private plugin.

Revision 4 is prepared locally and is not yet published. Hardware confirmation
on the issue-33 reporter's machine remains pending. The release workflow must
publish the tested revision before ordinary APT updates can deliver it.

### Automatic legacy migration in DEB revision 3

Revision 3 is prepared for review; it is not yet published to the signed feed.
The driver RFC is unchanged. The DEB adds Python 3 for conservative migration
using the same inventory rules as the standalone cleanup tool. RPMs do not run the migration helper.

On installation or upgrade, the DEB saves existing Quantum profiles and backend
policy under root-only `/var/backups/quantum-migration/preinstall.*` directories
before unpacking new files. Configuration then builds the replacement for every
installed kernel with usable headers. Only after all builds succeed does it
back up and retire recognized older Quantum DKMS registrations and manual
modules in `updates`/`extra`, then install the new module last. This ordering
prevents old DKMS removal from deleting the newly installed module. If a build
fails, this migration has not retired the older tar registration or manual
module files. Native-package upgrades still follow dpkg's existing maintainer
script lifecycle. Repair the error and run `sudo dpkg --configure quantum-dkms`
before rebooting.

The exact generated in-house backend policy is replaced with the RFC policy.
Customized conffiles retain ordinary dpkg handling. Shared configuration, user
home overrides, distro modules, other packages' files and unfamiliar/symlinked
paths are preserved or reported for review. Symlinks at incoming profile paths
stop pre-installation rather than being followed. Migration does not unload a
driver, restart services, remove APT configuration or enroll signing keys.

For recognized legacy installs, the revision-3 package removes the need to run a
separate cleanup first. The standalone tool remains optional recovery/uninstall
support. Backups are not automatically restored after a failed package
transaction: inspect them, repair/reconfigure the package, and restore custom
settings selectively before rebooting.

### Migrating manually with older packages or RPMs

Back up customized Quantum UCM/WirePlumber files and
`/etc/modprobe.d/quantum2626-backend.conf`. Native packages own the same profile
paths; compare/reapply local profile edits after installation. The backend policy
is a Debian conffile / RPM `%config(noreplace)` file: retain local settings only
after confirming they do not blacklist the new `snd-quantum` driver. Review any
`.dpkg-dist` or `.rpmnew` file. Reconcile custom `modules-load.d` rules separately.

Run `dkms status`. For older DEBs and RPMs without automatic migration, remove the **old tar-installed Quantum version only**, for example
`sudo dkms remove -m quantum -v 20260820.rfc1.s1148921 --all`, before the first native
install. Do not remove unrelated modules or run the tar installer over the native
package. This does not unload the currently running module. Subsequent native
upgrades/removals are handled by the package manager.

Remove with `sudo apt remove quantum-dkms`, `sudo dnf remove quantum-dkms`, or
`sudo zypper remove quantum-dkms`. Debian retains the backend conffile until
`sudo apt purge quantum-dkms`; RPM may retain modified config as `.rpmsave`.
Removal does not load a fallback driver. Plan a reboot and explicitly restore your
chosen fallback policy if needed.

## APT updates

The configured production endpoint is
[jamie-steele.github.io/presonus-quantum-linux](https://jamie-steele.github.io/presonus-quantum-linux/).
A local `.deb` installation alone does not subscribe to new releases. The feed
was deployed and verified from a fresh Ubuntu container on **2026-09-27**.

The dedicated signing key expires on **2027-09-27**. Its full fingerprint is:

```text
5F839BAB8E48F6572044A442D98AC6B03628D7BE
```

The [public key](../packaging/native/apt-signing-key.asc) is retained in Git for
independent verification. Download the keyring and source configuration:

```bash
APT_URL=https://jamie-steele.github.io/presonus-quantum-linux
curl -fsSLo quantum-archive-keyring.gpg "$APT_URL/quantum-archive-keyring.gpg"
curl -fsSLo quantum.sources "$APT_URL/quantum.sources"
gpg --show-keys --with-fingerprint quantum-archive-keyring.gpg
```

Confirm the fingerprint matches the value above and inspect `quantum.sources`
before installing either file. Then:

```bash
sudo install -d -m 0755 /etc/apt/keyrings
sudo install -m 0644 quantum-archive-keyring.gpg /etc/apt/keyrings/
sudo install -m 0644 quantum.sources /etc/apt/sources.list.d/quantum.sources
sudo apt update
sudo apt install --no-install-recommends --no-remove linux-headers-$(uname -r) quantum-dkms
```

The feed uses a dedicated `Signed-By` key and an opt-in `experimental` suite.
After explicitly installing `quantum-dkms`, ordinary `apt upgrade` can select newer
versions. Every version is still an experimental, unmerged RFC. APT configuration
does not automatically add this origin to unattended-upgrades. Remove
`/etc/apt/sources.list.d/quantum.sources` to stop receiving feed updates.

The feed retains published native versions, publishes checksums and signed
`InRelease`/`Release.gpg`, and expires metadata after 14 days. A daily workflow
refreshes signatures even without new RFCs. Each refresh supersedes an older
running or waiting refresh, so a stuck Pages deployment cannot hold the renewal
queue indefinitely. After deployment, a read-back check verifies the live
`InRelease` against the public key retained in Git and requires more than seven
days of validity remaining. The signing and deployment jobs have execution
timeouts; environment approval waits are recovered by the next refresh replacing
the old run, rather than by those execution timeouts. If expiry or signature validation
fails, repair publication/key configuration; never use `trusted=yes` or disable
APT authentication to work around it. Key rotation requires explicit review and
updating the installed keyring.

### Renewal recovery and monitoring

Watch **Quantum signed APT repository** failures and cancellations in Actions.
A successful signing job alone does not prove Pages deployed the refreshed feed.
To check the live endpoint without installing a package or changing local APT:

```bash
python3 scripts/release/apt_repository.py verify https://jamie-steele.github.io/presonus-quantum-linux
```

If a run is waiting at an environment gate, inspect the gate and deployment policy.
Cancel the stale **APT workflow run only**, then dispatch `apt-repository.yml` on
the default branch. Recheck the deployed signature, expiry, and an isolated APT
update before declaring recovery. Do not approve an old artifact whose signed
metadata is already expired. Keep `apt-signing` and `github-pages` branch
restrictions in place.

GitHub schedules can be delayed or disabled on inactive repositories. Check that
the daily schedule remains enabled; manual dispatch is the recovery path. The
14-day expiry still protects clients from indefinitely replayed metadata. The
signing key also has its own expiry: daily metadata renewal does not extend it.
Renew the key before the date above and distribute the updated public keyring
through an explicitly reviewed change.

## Maintainer activation

1. Merge the packaging changes onto the default branch. Run **Quantum native
   packages** manually with tag `rfc-20260820.rfc1.s1148921` to add packages to the
   first tar-only release. Later RFC publications call it automatically. For CLI:
   `gh workflow run native-packages.yml -f tag=rfc-20260820.rfc1.s1148921`.
2. Use **Settings > Pages > Source: GitHub Actions** only if this repository's
   Pages site can be dedicated to this feed. Deployment replaces the whole site;
   do not overwrite an existing documentation site. Otherwise adapt hosting first.
3. Provision a dedicated, expiring GPG signing key for this APT feed, not a personal
   or kernel-module signing key. Store its ASCII-armored private export as the
   `APT_SIGNING_KEY` secret in the protected `apt-signing` environment, restricted
   to the default branch. The noninteractive workflow expects an unencrypted
   automation key protected by GitHub's secret storage and environment access.
   Keep an offline backup/revocation certificate and plan renewal before expiry.
4. Set repository variable `APT_SIGNING_FINGERPRINT` to its full 40-character
   fingerprint. Publish the public key/fingerprint in a reviewed repository change
   and announce the Pages URL before asking users to trust it. No production key
   or fingerprint is created by the build scripts or the container tests.
5. Set repository variable `APT_REPOSITORY_ENABLED=true`, then run **Quantum signed
   APT repository**. Protect the `github-pages` environment and verify a client
   `apt update` against the deployed URL. Signing runs never install release code.
   Successful native/RFC workflows and the daily schedule then refresh the feed.

Published native assets are immutable. Staging revisions use `N~staging.BUILD`;
final master revisions use `N`. The master-native workflow must be dispatched
explicitly after staging promotion; see [release channels](RELEASE_CHANNELS.md).
 Re-running a partially uploaded revision
can reuse byte-identical assets; different content fails instead of overwriting.
Increment `packaging/native/revision` for packaging changes, then rerun the native
workflow on the same RFC tag. Only the tested revision is published, not the
synthetic next revision used by upgrade tests. APT includes a revision only after
its checksum and build-evidence assets are present.

The package publisher and APT signer are separate jobs/workflows with scoped
permissions. See [GitHub's Pages workflow requirements](https://docs.github.com/en/pages/getting-started-with-github-pages/using-custom-workflows-with-github-pages)
and [APT's Signed-By documentation](https://manpages.debian.org/bookworm/apt/sources.list.5.en.html).

## Install a source release

Download `quantum-<version>.tar.gz` and `SHA256SUMS` from the same release. Check
`sha256sum -c SHA256SUMS` before extracting. The source package works across the
listed distributions; it is not a Debian/RPM package or a precompiled module.

Install dependencies for your distribution and running kernel first:

| Distribution | Dependencies |
| --- | --- |
| Debian | `sudo apt install build-essential dkms linux-headers-$(uname -r) alsa-utils alsa-ucm-conf wireplumber initramfs-tools` |
| Ubuntu / Ubuntu-based systems | Same command; use your distribution's exact kernel header package for custom kernels. |
| Fedora | `sudo dnf install gcc make dkms kernel-devel-$(uname -r) kernel-headers alsa-utils alsa-ucm alsa-ucm-utils wireplumber dracut` |
| openSUSE Tumbleweed | `sudo zypper install gcc make dkms kernel-default-devel alsa-utils alsa-ucm-conf wireplumber dracut` |
| Arch | `sudo pacman -S --needed base-devel dkms linux-headers alsa-utils alsa-ucm-conf wireplumber mkinitcpio` |

On Arch use `linux-lts-headers` for `linux-lts`; other alternate kernels also need
matching headers. After an update, boot the kernel for which headers are installed
or supply `--kernel <release>` explicitly. The installer fails before copying files
when the target headers, DKMS, WirePlumber version, or initramfs tool are missing.

Back up any locally customized Quantum UCM, WirePlumber, and
`/etc/modprobe.d/quantum2626-backend.conf` files before installation. From the
extracted `quantum-<version>` directory:

```bash
sudo bash install.sh
# Alternatively target a specifically installed kernel:
# sudo bash install.sh --kernel <kernel-release>
```

The installer adds/builds/installs `quantum/<version>` through DKMS, installs the
desktop profile and appropriate WirePlumber policy, blacklists the legacy
`snd-quantum2626` autoload alias, and regenerates initramfs. It does not unload
modules, restart services, or open an audio device. Reboot when ready, then verify
`lspci -nnk` reports `snd_quantum` for the Quantum PCI function. Custom
`modules-load.d` entries or initramfs rules that explicitly load the old driver
must be reconciled separately. Do not load both drivers against the device.

DKMS handles subsequent kernel rebuilds. Secure Boot may reject an untrusted
module: use your distro's DKMS signing and key-enrollment procedure, then confirm
the signer with `modinfo`. Automated compilation does not prove key enrollment.

`WIREPLUMBER_SERIES=0.4|0.5` and
`INITRAMFS_TOOL=update-initramfs|dracut|mkinitcpio` override detection. For offline
packaging inspection use `WIREPLUMBER_SERIES=0.5 bash install.sh --stage /tmp/quantum-stage`.
Staging performs no DKMS, depmod, service, or initramfs operation. An existing source
directory for the same version is deliberately not overwritten; inspect a failed
installation before retrying.

## Remove or roll back

For an inventory and backed-up removal of recognized Ubuntu installations, see
[Ubuntu cleanup and reinstall](UBUNTU_CLEANUP.md). Preview first; custom/shared
configuration remains a manual review item. Cleanup does not establish the cause
of an audio or CPU problem.

Record the installed version with `dkms status`, then run
`sudo dkms remove -m quantum -v <version> --all` to remove that release's modules.
Keep or restore the UCM/WirePlumber files according to your chosen fallback.
Restore the saved backend policy, or install the in-house backend explicitly from
the repository using `sudo make -C driver install-inhouse`. Refresh initramfs with
the selected distro tool after any manual policy restoration, then reboot. Removing
a module on disk does not safely replace a driver that is already loaded.

Once DKMS has removed the version, its `/usr/src/quantum-<version>` source directory
can be removed after inspection. Never delete a different DKMS version or an
unrelated audio profile. The installer does not automatically remove older versions.

## Automated publication

`.github/workflows/rfc-release.yml` runs on changes for verification and polls
Patchwork every six hours on the GitHub default branch. A manual run can specify
a Patchwork **series ID**, or detect the oldest unpublished matching series.
The workflow must be merged/pushed to the default branch and Actions enabled;
GitHub may delay or disable scheduled runs in inactive repositories.

RFC discovery and source downloads make up to three attempts for timeouts,
connection interruptions, temporary DNS failures, and HTTP 408/429/500/502/503/504,
waiting two and then four seconds between attempts. Each attempt retains the
60-second socket timeout and response-size limit. Retry diagnostics go to stderr
so discovery stdout remains a series ID. Persistent failures still fail the run;
permission errors, invalid certificates, and invalid content are not retried.
This handles brief upstream outages, not prolonged service unavailability.

Discovery requires the ALSA project, Nicholas's exact public submitter address,
Quantum in the series name, an RFC subject, and a complete series. This is
source filtering, not cryptographic email authentication. A contributor branch
push does not count as an RFC. Changed author addresses or a transition from RFC
to merge-ready PATCH series require a reviewed detector update.

Each complete series is reconstructed in an empty temporary source tree, hashed,
and bundled. The original series is also checked against `driver/upstream.lock`.
Multipart full driver submissions work; incremental patches needing a kernel base
or a changed module layout fail visibly and require a packaging update. No failed
candidate is silently published or skipped. Backlogs drain one series per run.

New source archives are checked on Ubuntu 22.04/24.04, Debian 12/13, Fedora
43/44/45, openSUSE Tumbleweed, and Arch x86_64. Each disposable container
installs its own kernel headers and tests DKMS build/install/remove, UCM
parsing, and staged copies of both WirePlumber formats and backend policy. Logs
record image digest, distro, and exact kernel. Rolling images can reveal new
kernel incompatibilities and block release.

Native-package tests also run on pull requests, without release-write permission
or publication. The signed-APT tests resolve package dependencies against each
Ubuntu/Debian base's real repositories, in addition to verifying signatures,
downloads, upgrade selection and rejection of tampered/expired metadata.
Native lifecycle tests parse the installed package's UCM profile, not just the
source archive's profile. Evidence paths are unique per distro release.

The original `rfc-20260820.rfc1.s1148921` source archive remains immutable and has
the older Syntax-6 UCM and WirePlumber version probe. Jammy users should use native
revision 2 or newer; those source-installer fixes apply to newly generated bundles.

Only a successful full matrix permits publication. The publisher has a separate
write token, does not build upstream code, and uploads all assets to a draft before
marking it as a prerelease. Published tags are immutable in this workflow; an
interrupted draft can be retried. Tags include RFC date, revision, and Patchwork
series ID, so two submissions cannot silently replace each other.

Release snapshots do not advance the checkout's source pin. Update
`driver/upstream.lock` separately after reviewing a new RFC; keep the default source
build reproducible. GitHub's automatic repository source archives are the packaging
repository; download the attached `quantum-*.tar.gz` for the complete driver bundle.

## What the checks establish

[TASK-017](agents/tasks/closed/distribution-compatibility.md) records the expanded
revision-2 compatibility checks. Native publishing run
[36347531804](https://github.com/jamie-steele/presonus-quantum-linux/actions/runs/36347531804)
passed all six lifecycle and four signed-APT jobs; deployment
[36347753129](https://github.com/jamie-steele/presonus-quantum-linux/actions/runs/36347753129)
published the refreshed feed. A fresh Jammy client verified the production key,
selected revision 2, resolved dependencies with stock DKMS 2.8.7, downloaded the
authenticated DEB and parsed its extracted UCM profile without opening hardware.
The DEB SHA-256 was
`34bdded811d7e5b0efe2ea366b7c60ca0f1a2b5dbadaedf976bcc6f62c6239af`.

[TASK-016](agents/tasks/closed/native-package-distribution.md) records local native
install/reinstall/upgrade/removal checks for Ubuntu, Debian, Fedora, and openSUSE,
plus signed APT download, upgrade selection, tamper rejection, and expiry rejection.
The APT test used a disposable key and local file transport, not deployed Pages.
Fedora's header-only container emitted dracut diagnostics despite successful
scriptlet exits; bootable initramfs contents still require separate boot validation.

Local container verification on 2026-09-27 passed for all five targets with the
original RFC. The exact kernel versions and evidence limits are recorded in
[TASK-015](https://github.com/jamie-steele/presonus-quantum2626-linux/blob/HEAD/docs/agents/tasks/closed/rfc-release-integration.md).
The first hosted release, `rfc-20260820.rfc1.s1148921`, subsequently published
successfully. Native DEB/RPM assets were subsequently attached by
[run 36344718365](https://github.com/jamie-steele/presonus-quantum-linux/actions/runs/36344718365).
[Run 36344954793](https://github.com/jamie-steele/presonus-quantum-linux/actions/runs/36344954793)
signed and deployed the production APT feed. A fresh Ubuntu container then verified
the pinned production key, HTTPS `apt update`, dependency resolution, and package
download without installing or loading the driver. The downloaded DEB SHA-256 was
`1c3c56cb998226f5f41e08e7da9dff016474b37a4d51a448348897472fbc97cc`.

The matrix proves source and DKMS compatibility with the recorded packaged kernels
and validates staged integration. It does not prove boot, initramfs inclusion,
Secure Boot enrollment, Thunderbolt enumeration, or physical audio on those distros.
VM boot tests can extend that evidence, but emulated machines without the interface
cannot validate its DMA/audio path. Known upstream rate-transition and discovery
failures remain in `research/notes/CURRENT_STATUS.md`; every RFC release is experimental.

### Local DEB migration qualification

After building the native candidate and a synthetic next-revision upgrade, run:

```bash
python3 -m unittest discover -s tests -v
QUANTUM_NATIVE_BUNDLE=/absolute/source-downloads \
QUANTUM_NATIVE_PACKAGES=/absolute/native-candidate \
QUANTUM_NATIVE_UPGRADE=/absolute/synthetic-upgrade \
QUANTUM_NATIVE_EVIDENCE=/absolute/test-evidence \
  bash scripts/release/test-native-matrix.sh
```

The source-download directory contains the release tarball and `SHA256SUMS`;
package directories contain the DEBs and their `native-<revision>-manifest.json`.
This script uses the same package lifecycle and migration scripts as
CI for Ubuntu 22.04/24.04 and Debian 12/13. The migration case installs the old
tar release and fallback module, checks pre-unpack backups, deliberately fails a
replacement build, verifies old registrations remain, then retries configuration
and checks the new installation. Container results do not establish physical
audio, Secure Boot enrollment, or bootable initramfs acceptance.

The revision-3 DEB candidate passed local DockPipe qualification on 2026-10-23 for
Ubuntu 22.04/24.04 and Debian 12/13, including ordinary package upgrade/removal and
legacy migration. Debian migration fixtures include full matching kernel images
so the old tar installer's real initramfs refresh can run. The candidate rebuild
was byte-identical, and all original driver/build/license source files were
unchanged. Hosted native/RPM gates and revision-3 publication remain pending.
