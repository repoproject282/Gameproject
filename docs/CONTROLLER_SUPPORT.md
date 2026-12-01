# DualSense and gamepad support

## Input layout

The project uses Godot's standardized Joypad button/axis mapping so a DualSense connected over USB or Bluetooth can use the same InputMap as other mapped gamepads.

| Control | Game action |
|---|---|
| Left stick | Ground/flight movement |
| Right stick | Camera yaw and pitch |
| Cross | Light punch |
| Circle | Dodge |
| Square | Heavy attack |
| Triangle | Power ability |
| L1 | Parry |
| R1 | Air slam |
| L3 | Flight toggle |
| R3 | Rage finisher |
| D-pad up/down | Ascend/descend |
| D-pad right | Cycle ability |
| L2 | Aim and flight brake |
| L2 at 75% action deadzone | Precision aim |
| R2 | Flight boost |
| R2 at 72% action deadzone | Begin charged heavy attack; release to execute |

The left and right sticks use the standard Godot joypad axes. Trigger actions are separated by InputMap deadzones: normal aim/boost/braking can activate at a lower travel point, while precision aim and charged heavy require a deeper pull. The charge duration scales heavy attack damage, knockback and rage reward.

## Haptics

`ControllerFeedback` is an optional autoload using `Input.start_joy_vibration` and `Input.stop_joy_vibration`. It selects the first connected gamepad and safely returns without action if no controller is connected. Combat and movement send differentiated short pulses for light/heavy attacks, dodge, parry timing/success, finisher, damage, hard impacts and boost start.

Actual vibration depends on the controller, Android version, connection mode and platform driver. CI can validate the service and event mappings but cannot prove that a physical DualSense vibrates.

## Adaptive-trigger limitation

Godot's standard Joypad API exposes trigger axes and ordinary dual-motor vibration. It does not expose DualSense adaptive-trigger resistance/effect profiles. L2/R2 therefore use real analogue action strengths and explicit aim/charge thresholds, not simulated claims of adaptive resistance. A platform-specific native extension would be required for adaptive-trigger effects.

## Compatibility and testing

- Keyboard mappings remain present.
- Existing touch HUD actions remain present and unchanged.
- Controller support is additive through InputMap; gameplay systems still consume the same action names.
- Headless QA verifies axis/button mappings, threshold configuration and the haptics autoload. Physical DualSense Bluetooth/USB behaviour must still be checked on an Android device.
