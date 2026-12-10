# FrameMaker 3.0.2 demo

Verified on 2026-12-10. The KDE Xwayland session at 24-bit depth reached the Open File dialog. The full tutorial route was verified on authenticated Xvfb 21.1.26 at 1280×1024, 8-bit depth, display :196, with no window manager or scaling.
## Desktop terminal → Open File

From an X11 or Xwayland desktop terminal, run `./run-framemaker.sh`. Verify that the FrameMaker button bar and the **FrameMaker – Open File** dialog appear. The filename defaults to `Demo.doc`.

## Open File → Tutorial

Click **OK** with `Demo.doc` in the field. A document window titled with the path to `Demo.doc` appears. The rendered first page reads **Welcome to FrameMaker** and the status bar shows **1 of 21**.

## Tutorial → Next Page

Click the down-arrow button beside the zoom controls along the bottom of the document. The page heading changes to **Some FrameMaker features**, and the status bar shows **2 of 21**. Use the visible controls and current window geometry for any other display configuration. If startup ends before the dialog appears, rerun from the same desktop terminal with `./run-framemaker.sh --trace`.
