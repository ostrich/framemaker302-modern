# framemaker302-modern

Run FrameMaker 3.0X for Intel System V Release 4, package version 3.0.2, on modern x86-64 Linux. The original application runs as a 32-bit process through iBCS-US and displays on X11 or Xwayland.

## Setup and launch

From a terminal in your desktop session:

```sh
./setup.sh
./run-framemaker.sh
```

Click **OK** in the Open File dialog to open the prefilled `Demo.doc` tutorial. Use the down arrow beside the zoom controls for **Next Page**. See [the navigation notes](docs/ui-navigation.md) for the tested route.

Setup downloads the [FrameMaker iABI archive](https://files.42718.net/mirror/tenox/apps/framemaker/unix/3.x/frame30-iabi-installed.tar.gz), the [Dell UNIX disk-image kit](https://files.42718.net/mirror/tenox/os/dellunix/virt/dellunix22-lemu.tar.lz), and the pinned [iBCS-US source and corrections](https://github.com/mcpp-community/ibcs-us/tree/d425d6b84fa03be84455947e6c848ed5d76ae953). Downloads are checksum-verified and cached in `downloads/`. The Dell download is about 121 MiB. Setup reads three libraries from the disk image offline with `icat`.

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

The supported launch target is the built-in demo. Production licensing, editing and saving arbitrary documents, and printing are outside the tested workflow. The repository scripts are MIT-licensed. The patch to iBCS-US is under [GPL-2.0](licenses/GPL-2.0.txt). FrameMaker and the original Dell runtime are separate inputs.
