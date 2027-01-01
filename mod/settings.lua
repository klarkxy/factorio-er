data:extend({
  {
    type = "int-setting",
    name = "er-rpm-cap",
    setting_type = "startup",
    default_value = 0,
    minimum_value = 0,
    maximum_value = 60000,
    order = "a[mechanical]-a[rpm-cap]"
  },
  {
    type = "bool-setting",
    name = "er-replace-menu-simulations",
    setting_type = "startup",
    default_value = true,
    order = "a[general]-b[menu-simulations]"
  },
  {
    type = "int-setting",
    name = "er-mechanical-update-interval",
    setting_type = "runtime-global",
    default_value = 15,
    minimum_value = 1,
    maximum_value = 60,
    order = "b[perf]-a[mech-interval]"
  },
  {
    type = "string-setting",
    name = "er-inspector-mode",
    setting_type = "runtime-per-user",
    default_value = "native",
    allowed_values = { "native", "open", "hover", "off" },
    order = "c[ui]-0[inspector]"
  },
  {
    type = "int-setting",
    name = "er-overlay-range",
    setting_type = "runtime-per-user",
    default_value = 32,
    minimum_value = 8,
    maximum_value = 96,
    order = "c[ui]-a[overlay-range]"
  },
  {
    type = "bool-setting",
    name = "er-show-selection-overlays",
    setting_type = "runtime-per-user",
    default_value = true,
    order = "c[ui]-b[selection-overlays]"
  }
})
