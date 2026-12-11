# FrameMaker 3.0.2

Verified on 2026-12-10. The KDE Xwayland session at 24-bit depth reached the Maker button bar. The tutorial and document-saving routes were verified on authenticated Xvfb 21.1.26 at 1280×1024 and 8-bit depth, with no window manager or scaling.

On 2026-12-11, setup and the tutorial-open route also passed from a checkout path containing spaces, using authenticated Xvfb at 1280×1024 and 8-bit depth with no window manager or scaling. The launcher accepted an Xauthority path relative to the caller’s directory.

## Desktop terminal → Open

From an X11 or Xwayland desktop terminal, run `./run-framemaker.sh`. Verify that the FrameMaker button bar appears. Click **OPEN** to bring up the **FrameMaker - Open** file chooser.

## Open → Tutorial

Enter `Demo.doc` and click **OK**. A document window titled with the path to `Demo.doc` appears. The rendered first page reads **Welcome to FrameMaker** and the status bar shows **1 of 21**.

## Tutorial → Next Page

Click the down-arrow button beside the zoom controls along the bottom of the document. The page heading changes to **Some FrameMaker features** and the status bar shows **2 of 21**. Use the visible controls and current window geometry for any other display configuration. If startup ends before the button bar appears, rerun from the same desktop terminal with `./run-framemaker.sh --trace`.

## Open → Save a writable document

Enter the path of a writable document under `/home/`, which maps to `state/home/` on the host. From the document window use **File → Save**. A change to a writable copy of the tutorial persisted after reopening the saved document in a new process.
