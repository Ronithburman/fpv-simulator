# Main menu viewport validation

The main menu already fills its actual game viewport. `MainMenuView` has full-rect
anchors under a `CanvasLayer`; the `WorldEnvironment` fills the 3D viewport.
Only `ContentMargin` is inset (80 horizontal / 64 top reference pixels).
`FooterStrip` is anchored to both sides and the bottom, 104 reference pixels high.
The project uses a 1920x1080 reference with `canvas_items` / `expand`, so safe
margins and footer height scale at 720p, and other aspect ratios expand the canvas.

## Godot's embedded Game preview

The editor has a separate sizing policy from the game. Its default **Fixed Size**
uses the project's 1280x720 startup window override. A larger Game preview then
shows this game rectangle centered inside unused editor space. Scene anchors
cannot draw into that surrounding editor area.

In the **Game** preview, open the top-right options menu and choose **Stretch to
Fit**. Do not use Fixed Size or Keep Aspect Ratio when checking edge-to-edge
resizing. This changes the preview viewport dimensions; the game's existing
`expand` policy handles the new aspect ratio without distorting UI.

The local preference is `[game_view] embed_size_mode=2` in
`.godot/editor/project_metadata.cfg`. It is intentionally not tracked in Git.
A fresh checkout or removal of `.godot` may require selecting it again. If the
editor is already open when the metadata file is edited, use the menu to apply
the option to the live editor; its in-memory settings can overwrite disk edits.

Reference: https://docs.godotengine.org/en/stable/tutorials/editor/game_embedding.html

## Checks and captures

From the project directory:

```powershell
.\tests\validate.ps1
& 'C:\Apps\Godot\Godot_v4.7.2-stable_win64.exe' --path . --script res://tests/main_menu_smoke.gd -- --capture
```

Checks cover routing, focus, viewport bounds, safe margins and the footer at
1280x720, 1920x1080, 1600x1000 and 2560x1080. Rendered checks additionally sample
the background/footer at image corners. Captures are saved as
`.godot/menu-WIDTHxHEIGHT.png` and `.godot/menu-footer-focus-WIDTHxHEIGHT.png`.
These images capture the game viewport, not the surrounding Godot editor.
