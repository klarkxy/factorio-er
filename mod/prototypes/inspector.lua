-- On devices without a native window the ordinary open action can still bring
-- up engineering controls. The independent shortcut also works on native GUIs.
data:extend({
  {
    type = "custom-input",
    name = "er-inspect-entity",
    key_sequence = "ALT + I",
    consuming = "none",
    action = "lua"
  },
  {
    type = "custom-input",
    name = "er-open-passive",
    key_sequence = "",
    linked_game_control = "open-gui",
    consuming = "none",
    action = "lua"
  }
})
