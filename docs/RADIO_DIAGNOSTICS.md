# Stage 7A — radio input diagnostics

Open scenes/diagnostics/radio_diagnostics.tscn in Godot and press F6.
This isolated scene reads joystick input only; there is no drone, flight command,
calibration, arm action or connection to the playable session. F5 still starts the
existing main menu. Use mouse/keyboard to select the diagnostic device; radio
motion/buttons are consumed so they cannot activate the diagnostic UI.

## APIs and data

Input.get_connected_joypads(), joy_connection_changed, get_joy_name(),
get_joy_guid(), get_joy_info(), is_joy_known(), get_joy_axis(),
is_joy_button_pressed(), InputEventJoypadMotion and InputEventJoypadButton.
Polling at 10 Hz covers JOY_AXIS_MAX / JOY_BUTTON_MAX slots; events update selected
state and log button press/release indices. Labels explicitly report slots rather
than fabricated physical channel counts. Event history is bounded to 64 entries,
with the latest 12 displayed. Metadata is shown as returned by the platform.

The state helper can be exercised with simulated snapshots/events independently
of actual Windows hardware. Disconnect always invalidates a selected runtime ID,
clears live values and requires manual selection after reconnect. No matching by
name/GUID or automatic selection is performed. Runtime IDs can change or be reused.
GUID, USB vendor/product IDs and names are not unique physical identities. Optional
serial numbers and other metadata are displayed only if supplied; no stable identity
is guaranteed. get_joy_info may be empty or vary by backend/OS/driver.

Values are Godot-reported axes/buttons before THRUSTARC calibration/mapping, not
raw USB HID bytes. Windows/Godot controller mappings may normalize or remap values.
Godot's supported joystick abstraction may not expose every radio channel or HID
interface. A device merely visible in Windows is not necessarily exposed here.
Reference: https://docs.godotengine.org/en/latest/classes/class_input.html

## Pocket / Boxer manual check (hardware verification pending)

1. Launch diagnostics with no radio selected. Confirm no active input and compare
   any listed devices with Windows' existing USB game-controller panel (joy.cpl).
2. Connect one powered radio via a USB data cable using its supported USB joystick
   mode. Consult the radio's own instructions for the correct port and firmware
   USB-mode prompt; do not assume storage mode is joystick mode. No firmware or
   driver installation is part of this stage.
3. Select its entry manually. Record name, runtime ID, GUID and available metadata.
   Move ONE stick axis at a time through full travel. Record changing indices,
   center/end values and direction. Test each desired switch/button; some switches
   may appear as axes rather than buttons. No stick function is presumed.
4. Unplug it while moving a stick. The active selection must clear immediately on
   Godot's disconnect notification; axes/buttons must show unavailable. Reconnect,
   record the new ID, and confirm no auto-selection. Select it again manually.
5. Repeat with the other radio, then attach both and switch selection. Moving the
   unselected radio must not affect selected live values. Repeat disconnect/replug
   of each, including identical names/GUIDs if observed.
6. Record OS/radio firmware, USB mode/port/cable, metadata and actual axis/button
   observations. A screenshot or short recording helps diagnose missing channels.
   No Pocket/Boxer support is verified until these real checks pass.

If no joystick appears, report that limitation and Windows/Godot observations.
Do not assign guessed axes or proceed to flight/calibration to work around it.

## Validation and next stage

.\tools\dev.ps1 -Task Validate includes tests/radio_diagnostics_tests.gd.
Tests use SIMULATED radio names/IDs and InputEvent objects; they do not emulate
USB enumeration or establish hardware compatibility. The actual scene is also
loaded against the real Godot API with no automatic selection.

After hardware review, Stage 7B could add a versioned calibration Resource with
user-confirmed device/profile association, explicit channel assignments, measured
min/center/max, inversion, dead zones and separate unipolar throttle handling.
Retain raw diagnostics and disconnect invalidation. Ambiguous/reconnected devices
must require confirmation; serial/GUID metadata is a hint, not universal identity.
Flight routing and radio arming remain a separate approved stage. No 7B code exists.
