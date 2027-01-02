-- Factorio: Megastructures — Wave 1 Megastructure Core #5: Magnetic-Confinement Tokamak Fusion Reactor
-- Seamlessly elevates the existing 5x5 `er-fusion-reactor` (defined in prototypes/cryogenics.lua)
-- into a multi-physics Megastructure Core while preserving 100% save & `nuclear_cryo_test` compatibility:
--   - Keeps prototype ID, 5x5 footprint, 5 fluidbox indices/ports, 10 MW confinement power,
--     `er-fusion-confinement-cycle` recipe, and `er-nuclear-fusion` technology intact.
--   - Expands water/steam fluidbox buffers (3000 -> 4000) so 5.50x full-Q operation (3300/s)
--     never stutters, and enables thermal/metrology engineering modules alongside standard slots.

local FULL_ALLOWED_EFFECTS = { "speed", "consumption", "productivity", "pollution", "quality" }

local proto = data.raw["assembling-machine"] and data.raw["assembling-machine"]["er-fusion-reactor"]
if proto then
  proto.allowed_effects = FULL_ALLOWED_EFFECTS
  proto.effect_receiver = {
    uses_local_effects = true,
    uses_module_effects = true,
    uses_beacon_effects = false,
    uses_surface_effects = true,
    speed_limits = { low = -0.98, high = 100 }
  }

  -- Preserve exact fluidbox indices (1=brine, 2=water, 3=cryo in, 4=steam out, 5=hot return)
  -- and port coordinates while providing headroom for 5.50x high-Q steam generation (320 MW).
  if proto.fluid_boxes then
    if proto.fluid_boxes[2] and (proto.fluid_boxes[2].volume or 0) < 4000 then
      proto.fluid_boxes[2].volume = 4000
    end
    if proto.fluid_boxes[4] and (proto.fluid_boxes[4].volume or 0) < 4000 then
      proto.fluid_boxes[4].volume = 4000
    end
  end

  -- Allow discipline-authentic thermal & metrology modules alongside base module categories.
  local mod_cats = {}
  local seen = {}
  local function add_cat(cat)
    if data.raw["module-category"] and data.raw["module-category"][cat] and not seen[cat] then
      seen[cat] = true
      mod_cats[#mod_cats + 1] = cat
    end
  end
  for _, c in ipairs({
    "speed", "productivity", "efficiency", "quality",
    "er-mod-cat-thermal", "er-mod-cat-metrology"
  }) do
    add_cat(c)
  end
  if #mod_cats > 0 then
    proto.allowed_module_categories = mod_cats
  end
end
