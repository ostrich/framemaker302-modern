# framemaker302-modern

Run FrameMaker 3.0X for Intel System V Release 4, package version 3.0.2, in a self-contained environment on modern x86-64 Linux. Setup writes only within the checkout and requires no root privileges or changes to system files. The original application runs through iBCS-US inside bubblewrap and opens its windows on your existing X11 or Xwayland desktop.

## Setup and launch

From a terminal in your desktop session:

```sh
./setup.sh
./run-framemaker.sh
```

Click **OPEN**, enter `Demo.doc`, and click **OK** to open the bundled tutorial. Use the down arrow beside the zoom controls for **Next Page**. See [the navigation notes](docs/ui-navigation.md) for the tested route.

Setup downloads the [FrameMaker iABI archive](https://files.42718.net/mirror/tenox/apps/framemaker/unix/3.x/frame30-iabi-installed.tar.gz), the [Dell UNIX disk-image kit](https://files.42718.net/mirror/tenox/os/dellunix/virt/dellunix22-lemu.tar.lz), and the pinned [iBCS-US source and corrections](https://github.com/mcpp-community/ibcs-us/tree/d425d6b84fa03be84455947e6c848ed5d76ae953). Downloads are checksum-verified and cached in `downloads/`. The Dell download is about 121 MiB. Setup extracts the bundled `framepasswd` into `state/` and reads three libraries from the Dell disk image offline with `icat`.

If you already have the media, put both archives in the repo root or specify their absolute paths:

```sh
FRAMEMAKER_ARCHIVE=/path/to/frame30-iabi-installed.tar.gz \
DELL_ARCHIVE=/path/to/dellunix22-lemu.tar.lz ./setup.sh
```

## Requirements

- x86-64 Linux with 32-bit execution and unprivileged user namespaces enabled.
- A local X11 or Xwayland session, `bubblewrap`, and `xauth`.
- For setup, Bash, `curl`, `bsdtar`, `qemu-img`, Sleuth Kit (`icat`), `flock`, `unshare`, `patch`, GNU Make, and GCC with 32-bit code generation and binutils. The iBCS-US build is freestanding and uses the host’s Linux C headers.

## Layout

- `app/` holds the original FrameMaker files.
- `compat/` holds the three Dell libraries and the compiled iBCS-US launcher.
- `state/home/` is the application’s writable home, visible to it as `/home`.
- `patches/framemaker-svr4.patch` adapts iBCS-US for Dell’s ELF interpreter, SVR4 memory mappings, and X11 STREAMS transport.

Bubblewrap presents the staged files at the paths the application expects, including `/usr/frame`. It maps the current X socket to the Dell client’s expected display `:0`. Add `--trace` for translated syscall logging.

## Licensed Maker

The launcher uses `state/framepasswd` by default. The archived license includes the `:0` display name that the launcher presents to FrameMaker. Setup preserves an existing nonempty license file.

Put writable documents in `state/home/` and open them from `/home/` in FrameMaker. Opening, editing, saving and reopening a local document were verified using a fixed license. License servers and printing are untested.

The repository scripts are MIT-licensed. The patch to iBCS-US is under [GPL-2.0](licenses/GPL-2.0.txt). FrameMaker and the original Dell runtime are separate inputs.
