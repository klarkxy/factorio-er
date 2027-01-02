"""Ground-route atlas specification. Ports are (side, lateral offset, material).
Side 0 is north. Positive offsets follow the clockwise edge direction.
"""
from dataclasses import dataclass


@dataclass(frozen=True)
class Model:
    module: str
    builder: str
    width: int = 3
    variants: int = 1
    ports: tuple = ()
    height: int = 0
    frames: int = 24
    moving_shadow: bool = False
    mask: int | None = None

    @property
    def span(self):
        return max(self.width, self.height)+3


THROUGH = ((1,0,"shaft"),(3,0,"shaft"))
DRIVE = THROUGH + ((2,0,"shaft"),)
OIL = ((0,0,"in"),)
HEAT2 = tuple((edge, x, "heat") for edge in range(4) for x in (-.5,.5))
HEAT3 = tuple((edge, 0, "heat") for edge in range(4))
MODELS = {
    "distillation-stage": Model("process","column",3,4,(
        (3,0,"in"),(2,0,"in"),(2,-1,"heat"),(2,1,"heat"),
        (0,-1,"out"),(0,0,"out"),(0,1,"out"))),
    "reflux-condenser": Model("process","condenser",3,4,(
        (2,0,"in"),(3,0,"water"),(0,0,"out"),(1,0,"out"))),
    "heat-exchanger": Model("process","exchanger",3,4,(
        (3,1,"in"),(1,1,"water"),(3,-1,"out"),(1,-1,"out"))),
    "flare-stack": Model("process","stack_flare",2,4,((3,-.5,"in"),(1,.5,"in"))),
    "solid-incinerator": Model("process","incinerator",2),
    "effluent-evaporator": Model("process","evaporator",3,4,(
        (0,0,"heat"),(2,0,"heat"),(3,0,"in"),(1,0,"in"))),
    "cooling-fin": Model("process","radiator",1,1,HEAT3,frames=0),
    "electric-heater": Model("process","resistance",2,1,HEAT2),
    "waste-heat-recoverer": Model("process","recovery",2,1,HEAT2,frames=0),
    "thermal-accumulator": Model("process","accumulator",3,1,HEAT3,frames=0),
    "magnet-pole": Model("process","pole",2,frames=0),
    "magnetic-sorter": Model("process","sorter",3),
    "high-pressure-turbine": Model("process","turbine",3,4,THROUGH+OIL+((2,0,"in"),),height=5),
    **{f"shaft-{mask:02d}": Model("drive","drive",1,frames=16,mask=mask) for mask in range(16)},
    "mechanical-inserter": Model("drive","platform",1,2,THROUGH,frames=0),
    "crusher-screener": Model("mill","mill",3,4,THROUGH+OIL),
    "precision-lathe": Model("mill","lathe",3,4,THROUGH+OIL),
    "rolling-mill": Model("mill","roller",3,4,THROUGH+OIL),
    "scrap-recycler": Model("distinct","shredder",3,2,THROUGH),
    "hand-crank": Model("mill","crank",2,2,((1,-.5,"shaft"),(1,.5,"shaft"),(3,-.5,"shaft"),(3,.5,"shaft"))),
    "gearbox": Model("mill","gearbox",1,2,((0,0,"shaft"),(2,0,"shaft")),frames=16),
    "underground-shaft": Model("mill","tunnel",1,4,((0,0,"shaft"),),frames=0),
    "underground-heat-pipe": Model("mill","tunnel",1,4,((0,0,"heat"),),frames=0),
    "clutch": Model("mill","clutch",1,1,tuple((side,0,"shaft") for side in range(4)),frames=0),
    "large-windmill": Model("mill","turbine",5,4,DRIVE,frames=32,moving_shadow=True),
    "waterwheel": Model("power", "wheel", 3, 4, DRIVE),
    "flywheel": Model("power", "inertia", 3, 2, THROUGH),
    "steam-engine": Model("power", "prime", 3, 2, THROUGH+OIL+((2,0,"in"),)),
    "combustion-engine": Model("distinct", "combustion", 3, 4, THROUGH+OIL),
    "generator": Model("distinct", "generator", 3, 2, THROUGH),
    "electric-motor": Model("distinct", "motor", 3, 2, THROUGH),
    "blower": Model("distinct", "blower", 2, 4, ((0,0,"chute"),(1,-.5,"shaft"),
        (1,.5,"shaft"),(3,-.5,"shaft"),(3,.5,"shaft"),(2,-.5,"shaft"),(2,.5,"shaft"))),
    "electric-fan": Model("distinct", "electric", 2, 4, ((0,0,"chute"),)),
    "launch-pad": Model("launch", "apron", 9, frames=0, moving_shadow=True),
    "rocket-assembly-bay": Model("launch", "bay", 5, 1, ((1,0,"in"),(3,0,"in")), frames=40),
    "propellant-umbilical": Model("launch", "umbilical", 3, 4, (
        (3,1,"water"),(3,-1,"in"),(0,0,"out"),(1,0,"out"))),
    "launch-control-station": Model("launch", "control", frames=48),
    "firebox": Model("heat", "heater", 2, 1, HEAT2),
    "combustion-chamber": Model("heat", "chamber", 3, 1, HEAT3),
    "basic-smelter": Model("heat", "furnace", 2, 1, HEAT2),
    "central-smelter": Model("heat", "foundry", 3, 1, HEAT3),
    "heat-boiler": Model("heat", "boiler", 3, 4, (
        (0,0,"out"),(1,.5,"water"),(2,0,"heat"),(3,-.5,"water")), height=2),
    "windmill": Model("shop", "wind", 3, 4, DRIVE, moving_shadow=True),
    "mechanical-assembler": Model("shop", "press", 3, 4, THROUGH+OIL+((2,0,"out"),)),
    "mechanical-drill": Model("shop", "miner", 3, 4, THROUGH+((0,0,"chute"),)),
    "research-center": Model("shop", "lab", 3, 1, THROUGH),
    # Issue #29 / #36 / #37 Advanced Optional Megastructure Models
    "fission-reactor": Model("advanced", "fission_reactor", 5, 1,
        tuple((edge, x, "heat") for edge in range(4) for x in (-2, 0, 2))),
    "fusion-reactor": Model("advanced", "fusion_reactor", 5, 1, (
        (3,-1,"in"), (3,1,"water"), (2,1,"water"), (2,-1,"water"),
        (0,-1,"out"), (0,1,"out"), (1,0,"out"))),
    "heat-pump": Model("advanced", "heat_pump", 3, 4, (
        (3,1,"water"), (3,-1,"in"), (1,-1,"water"), (1,1,"out"))),
    "cooling-tower": Model("advanced", "cooling_tower", 3, 4, (
        (3,0,"in"), (1,0,"in"), (2,0,"water"))),
    "bioreactor": Model("advanced", "bioreactor", 3, 4, (
        (3,0,"water"), (2,0,"in"), (0,0,"out"), (1,0,"out"))),
    "blast-furnace": Model("advanced", "blast_furnace", 4, 1, (
        (2,.5,"heat"), (2,-.5,"heat"), (0,-.5,"out"), (0,.5,"out"),
        (3,0,"in"), (1,0,"in"))),
    "molten-pool": Model("advanced", "molten_pool", 3, 1,
        tuple((edge, 0, "out") for edge in range(4)), frames=0),
    "casting-machine": Model("advanced", "casting_machine", 3, 4, (
        (3,0,"in"), (1,0,"in"))),
    "superconducting-coil": Model("advanced", "superconducting_coil", 2, 1, (
        (3,0,"water"), (1,0,"out"))),
    "induction-heater": Model("advanced", "induction_heater", 3, 1),
    "particle-injector": Model("advanced", "particle_injector", 3, 4),
    "accelerator-cavity": Model("advanced", "accelerator_cavity", 3, 1),
    "bending-magnet": Model("advanced", "bending_magnet", 3, 4, frames=0),
    "beam-extractor": Model("advanced", "beam_extractor", 3, 4, frames=0),
    "particle-target": Model("advanced", "particle_target", 3, 1),
    "laser-emitter": Model("advanced", "laser_emitter", 3, 4),
    "optical-processor": Model("advanced", "optical_processor", 3, 1),
    "solar-heliostat": Model("advanced", "solar_heliostat", 2, 1),
    "optical-absorber": Model("advanced", "optical_absorber", 2, 1, HEAT2, frames=0),
    "optical-pv": Model("advanced", "optical_pv", 2, 1, frames=0),
    # Unified industrial remodels for active vanilla buildings
    "van-chemical-plant": Model("vanilla", "chemical_plant", 3, 4),
    "van-oil-refinery": Model("vanilla", "oil_refinery", 5, 4),
    "van-centrifuge": Model("vanilla", "centrifuge", 3, 1),
    "van-heat-exchanger": Model("vanilla", "heat_exchanger", 3, 4, (
        (0,0,"out"),(1,.5,"water"),(2,0,"heat"),(3,-.5,"water")), height=2),
    "van-steam-turbine": Model("vanilla", "steam_turbine", 3, 2, (
        (0,0,"out"),(2,0,"out")), height=5),
    "van-storage-tank": Model("vanilla", "storage_tank", 3, 2, frames=0),
    "van-solar-panel": Model("vanilla", "solar_panel", 3, 1, frames=0),
    "van-accumulator": Model("vanilla", "accumulator", 2, 1),
    "van-substation": Model("vanilla", "substation", 2, 1, frames=0),
    "van-roboport": Model("vanilla", "roboport", 4, 1),
    "van-radar": Model("vanilla", "radar", 3, 1),
    "van-electric-mining-drill": Model("vanilla", "electric_mining_drill", 3, 4),
    # Wave 1 Megastructure Cores (#59)
    "bucket-wheel-excavator": Model("megacores", "bucket_wheel_excavator", width=7, variants=4, ports=(
        (1, 0, "shaft"), (3, 0, "shaft"), (2, 0, "water"), (0, 0, "chute")), frames=24, moving_shadow=True),
    "deep-crust-borehole": Model("megacores", "deep_crust_borehole", width=7, variants=4, ports=(
        (3, -1, "shaft"), (3, 1, "shaft"), (1, -1, "shaft"), (1, 1, "shaft"),
        (3, 0, "water"), (2, 0, "water"), (1, 0, "out"), (0, -1, "out"), (0, 1, "out")), frames=24),
    "forging-press": Model("megacores", "forging_press", width=5, variants=2, ports=(
        (3, 0, "shaft"), (1, 0, "shaft"),
        (0, -1, "heat"), (0, 1, "heat"), (2, -1, "heat"), (2, 1, "heat"),
        (3, -1, "in"), (1, -1, "in"), (3, 1, "in"), (1, 1, "in")), frames=24),
    "mass-driver-launcher": Model("megacores", "mass_driver_launcher", width=5, height=7, variants=1, frames=0),
    "mass-driver-catcher": Model("megacores", "mass_driver_catcher", width=5, variants=1, ports=(
        (3, 0, "shaft"), (1, 0, "shaft")), frames=0),
}
