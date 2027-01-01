-- Shared by Factorio's prototype and control stages. SI units, 15 °C cold.
-- A firebox, two surface pipes and one hearth store 2.01 MJ at 350 °C.
-- A short branch fits a single coal even including the temperature gradients.
-- Keep dense storage in accumulators. Long runs still cost heat and headroom.
return {
  firebox_w = 450000,
  firebox_j_per_c = 2100,
  pipe_j_per_c = 1500,
  chamber_w = 4500000,
  chamber_j_per_c = 24000,
  basic = {speed = 2, watts = 90000, j_per_c = 900},
  central = {speed = 3, watts = 120000, j_per_c = 8000},
  blast = {speed = 3, watts = 480000, j_per_c = 36000}
}
