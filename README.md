# FrameMaker 3.0.2 on modern Linux

Run FrameMaker 3.0X for Intel System V Release 4, distributed as package version 3.0.2.

**No system-wide install.** Run setup and launch as your regular user. The scripts leave host packages and system configuration untouched. The runtime, downloads, and default app profile live in this checkout.

## Setup and launch

Run these commands from a terminal in your X11 or Xwayland session:

```sh
./setup.sh
./run-framemaker.sh
```

Setup downloads the [FrameMaker iABI archive](https://files.42718.net/mirror/tenox/apps/framemaker/unix/3.x/frame30-iabi-installed.tar.gz), the [Dell UNIX disk-image kit](https://files.42718.net/mirror/tenox/os/dellunix/virt/dellunix22-lemu.tar.lz), and the pinned [iBCS-US source and corrections](https://github.com/mcpp-community/ibcs-us/tree/d425d6b84fa03be84455947e6c848ed5d76ae953). Downloads are checksum-verified and cached in `downloads/`. The Dell download is about 121 MiB.

If you already have the media, put both archives in the repo root or specify their absolute paths:

```sh
FRAMEMAKER_ARCHIVE=/path/to/frame30-iabi-installed.tar.gz \
DELL_ARCHIVE=/path/to/dellunix22-lemu.tar.lz ./setup.sh
```

## Requirements

- x86-64 Linux with 32-bit execution and unprivileged user namespaces enabled.
- For launch, a local X11 or Xwayland session, `bwrap` (bubblewrap), `xauth`, and `flock`.
- For setup, Bash, `bsdtar`, `flock`, `unshare`, `patch`, GNU Make, and GCC with 32-bit code generation and binutils. The iBCS-US build is freestanding and uses the host’s Linux C headers. Install `curl` for automatic downloads.

## Using FrameMaker

Click **OPEN**, enter `Demo.doc`, and click **OK** to open the bundled tutorial. Use the down arrow beside the zoom controls for **Next Page**. See [the navigation notes](docs/ui-navigation.md) for the tested route.

The launcher uses the license in `state/framepasswd`. Setup preserves an existing nonempty license file. Put writable documents in `state/home/` and open them from `/home/` in FrameMaker. Opening, editing, saving and reopening a local document were verified using a fixed license. License servers and printing are untested.

Add `--trace` for translated syscall logging.

## How it works

Setup only needs three libraries from the pinned Dell UNIX image. It builds a [small extractor](tools/extract-dell-library.c) with the GCC already required for iBCS-US, so users can skip installing `qemu-img` and Sleuth Kit (`icat`). The extractor reads UFS directly inside the QCOW2 image, skipping the intermediate raw disk image. Setup verifies each library's SHA-256 hash.

Setup builds iBCS-US with the patch in `patches/framemaker-svr4.patch`. iBCS-US translates the Intel SVR4 executable's system calls and adapts Dell's memory mappings, ELF interpreter, and X11 STREAMS transport.

The iBCS-US build directory under `/tmp` and the launcher's temporary Xauthority file are removed on exit.

Bubblewrap presents the staged application as `/usr/frame` and the writable profile as `/home`. The launcher maps the host X11 socket and its authentication to guest display `:0`, the display name in the archived license.

## License

The repository scripts are MIT-licensed. The patch to iBCS-US is under [GPL-2.0](licenses/GPL-2.0.txt). FrameMaker and the original Dell runtime are separate inputs.
