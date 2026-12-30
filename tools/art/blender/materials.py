"""
Procedural Heavy Factorio Industrial Material Library (Blender 5.2+ Cycles).

All colors are calibrated in **linear-light RGB** (`srgb_hex()` converts sRGB hex codes
with exact IEC 61966-2-1 gamma) directly against vanilla Factorio 2.1 `assembling-machine-1`
and `pipe` assets: deep charcoal-gunmetal cast iron, warm rust/grease patina, weathered
verdigris-olive armor plates, bright turned steel shafts with high-contrast black keyways,
rich aged bronze/brass gears & bushings, dark oiled oak timber, and copper tubing.
"""

from __future__ import annotations

import bpy


def _c(u8: int) -> float:
    x = u8 / 255.0
    return x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4


def srgb(hex_str: str, alpha: float = 1.0) -> tuple[float, float, float, float]:
    h = hex_str.lstrip("#")
    return (_c(int(h[0:2], 16)), _c(int(h[2:4], 16)), _c(int(h[4:6], 16)), alpha)


def _get_or_build(name: str, builder):
    mat = bpy.data.materials.get(name)
    if mat is not None:
        return mat
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()
    builder(mat, nodes, links)
    return mat


def mat_cast_iron(variant: str = "dark") -> bpy.types.Material:
    """Deep weathered gunmetal cast iron with foundry pitting, warm rust patches, and beveled specular edges."""
    base_col = srgb("#484440") if variant == "dark" else srgb("#615c57")
    grime_col = srgb("#282522")
    rust_col = srgb("#7d4927")

    def build(mat, nodes, links):
        out = nodes.new("ShaderNodeOutputMaterial")
        bsdf = nodes.new("ShaderNodeBsdfPrincipled")
        bsdf.inputs["Metallic"].default_value = 0.78
        links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

        tc = nodes.new("ShaderNodeTexCoord")

        pit_noise = nodes.new("ShaderNodeTexNoise")
        pit_noise.inputs["Scale"].default_value = 28.0
        pit_noise.inputs["Detail"].default_value = 8.0
        pit_noise.inputs["Roughness"].default_value = 0.68
        links.new(tc.outputs["Object"], pit_noise.inputs["Vector"])

        rust_noise = nodes.new("ShaderNodeTexNoise")
        rust_noise.inputs["Scale"].default_value = 4.8
        rust_noise.inputs["Detail"].default_value = 5.0
        links.new(tc.outputs["Object"], rust_noise.inputs["Vector"])

        rust_ramp = nodes.new("ShaderNodeValToRGB")
        rust_ramp.color_ramp.elements[0].position = 0.48
        rust_ramp.color_ramp.elements[0].color = (0, 0, 0, 1)
        rust_ramp.color_ramp.elements[1].position = 0.76
        rust_ramp.color_ramp.elements[1].color = (0.55, 0.55, 0.55, 1)
        links.new(rust_noise.outputs["Fac"], rust_ramp.inputs["Fac"])

        mix_grime = nodes.new("ShaderNodeMixRGB")
        mix_grime.inputs["Color1"].default_value = grime_col
        mix_grime.inputs["Color2"].default_value = base_col
        links.new(pit_noise.outputs["Fac"], mix_grime.inputs["Fac"])

        mix_rust = nodes.new("ShaderNodeMixRGB")
        links.new(rust_ramp.outputs["Color"], mix_rust.inputs["Fac"])
        links.new(mix_grime.outputs["Color"], mix_rust.inputs["Color1"])
        mix_rust.inputs["Color2"].default_value = rust_col

        ao = nodes.new("ShaderNodeAmbientOcclusion")
        ao.samples = 8
        ao.inputs["Distance"].default_value = 0.32
        mix_ao = nodes.new("ShaderNodeMixRGB")
        mix_ao.blend_type = "MULTIPLY"
        mix_ao.inputs["Fac"].default_value = 0.72
        links.new(mix_rust.outputs["Color"], mix_ao.inputs["Color1"])
        links.new(ao.outputs["AO"], mix_ao.inputs["Color2"])
        links.new(mix_ao.outputs["Color"], bsdf.inputs["Base Color"])

        # Real 3D bevel normal catches sun glints along edges naturally without washing out flat faces!
        bevel = nodes.new("ShaderNodeBevel")
        bevel.samples = 6
        bevel.inputs["Radius"].default_value = 0.022

        bump = nodes.new("ShaderNodeBump")
        bump.inputs["Strength"].default_value = 0.16
        bump.inputs["Distance"].default_value = 0.012
        links.new(pit_noise.outputs["Fac"], bump.inputs["Height"])
        links.new(bevel.outputs["Normal"], bump.inputs["Normal"])
        links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])

        rough_map = nodes.new("ShaderNodeMapRange")
        rough_map.inputs["To Min"].default_value = 0.38
        rough_map.inputs["To Max"].default_value = 0.62
        links.new(pit_noise.outputs["Fac"], rough_map.inputs["Value"])
        links.new(rough_map.outputs["Result"], bsdf.inputs["Roughness"])

    return _get_or_build(f"ER_CastIron_{variant}", build)


def mat_verdigris_plate() -> bpy.types.Material:
    """Factorio iconic weathered olive-verdigris painted armor plate with warm rust mottling."""
    def build(mat, nodes, links):
        out = nodes.new("ShaderNodeOutputMaterial")
        bsdf = nodes.new("ShaderNodeBsdfPrincipled")
        bsdf.inputs["Metallic"].default_value = 0.52
        bsdf.inputs["Roughness"].default_value = 0.48
        links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

        tc = nodes.new("ShaderNodeTexCoord")
        noise = nodes.new("ShaderNodeTexNoise")
        noise.inputs["Scale"].default_value = 6.5
        noise.inputs["Detail"].default_value = 6.0
        links.new(tc.outputs["Object"], noise.inputs["Vector"])

        ramp = nodes.new("ShaderNodeValToRGB")
        ramp.color_ramp.elements[0].position = 0.42
        ramp.color_ramp.elements[1].position = 0.72
        links.new(noise.outputs["Fac"], ramp.inputs["Fac"])

        mix1 = nodes.new("ShaderNodeMixRGB")
        mix1.inputs["Color1"].default_value = srgb("#4a5e53")
        mix1.inputs["Color2"].default_value = srgb("#7d502e")
        links.new(ramp.outputs["Color"], mix1.inputs["Fac"])

        ao = nodes.new("ShaderNodeAmbientOcclusion")
        ao.samples = 8
        ao.inputs["Distance"].default_value = 0.30
        mix_ao = nodes.new("ShaderNodeMixRGB")
        mix_ao.blend_type = "MULTIPLY"
        mix_ao.inputs["Fac"].default_value = 0.68
        links.new(mix1.outputs["Color"], mix_ao.inputs["Color1"])
        links.new(ao.outputs["AO"], mix_ao.inputs["Color2"])
        links.new(mix_ao.outputs["Color"], bsdf.inputs["Base Color"])

        bevel = nodes.new("ShaderNodeBevel")
        bevel.samples = 6
        bevel.inputs["Radius"].default_value = 0.020
        bump = nodes.new("ShaderNodeBump")
        bump.inputs["Strength"].default_value = 0.12
        bump.inputs["Distance"].default_value = 0.01
        links.new(noise.outputs["Fac"], bump.inputs["Height"])
        links.new(bevel.outputs["Normal"], bump.inputs["Normal"])
        links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])

    return _get_or_build("ER_VerdigrisPlate", build)


def mat_turned_steel() -> bpy.types.Material:
    """Turned industrial carbon steel for shafts, augers, pinions, and press rams."""
    def build(mat, nodes, links):
        out = nodes.new("ShaderNodeOutputMaterial")
        bsdf = nodes.new("ShaderNodeBsdfPrincipled")
        bsdf.inputs["Metallic"].default_value = 0.90
        links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

        tc = nodes.new("ShaderNodeTexCoord")
        wave = nodes.new("ShaderNodeTexWave")
        wave.wave_type = "BANDS"
        wave.inputs["Scale"].default_value = 18.0
        wave.inputs["Distortion"].default_value = 1.6
        links.new(tc.outputs["Object"], wave.inputs["Vector"])

        mix_c = nodes.new("ShaderNodeMixRGB")
        mix_c.inputs["Color1"].default_value = srgb("#9aa1a8")
        mix_c.inputs["Color2"].default_value = srgb("#686f76")
        links.new(wave.outputs["Fac"], mix_c.inputs["Fac"])
        links.new(mix_c.outputs["Color"], bsdf.inputs["Base Color"])

        rmap = nodes.new("ShaderNodeMapRange")
        rmap.inputs["To Min"].default_value = 0.24
        rmap.inputs["To Max"].default_value = 0.38
        links.new(wave.outputs["Fac"], rmap.inputs["Value"])
        links.new(rmap.outputs["Result"], bsdf.inputs["Roughness"])

        bevel = nodes.new("ShaderNodeBevel")
        bevel.samples = 4
        bevel.inputs["Radius"].default_value = 0.012
        links.new(bevel.outputs["Normal"], bsdf.inputs["Normal"])

    return _get_or_build("ER_TurnedSteel", build)


def mat_keyway_dark() -> bpy.types.Material:
    """Deep oil-black milled keyway / sump recess so shaft & gear rotation pops with high contrast."""
    def build(mat, nodes, links):
        out = nodes.new("ShaderNodeOutputMaterial")
        bsdf = nodes.new("ShaderNodeBsdfPrincipled")
        bsdf.inputs["Base Color"].default_value = srgb("#161514")
        bsdf.inputs["Metallic"].default_value = 0.55
        bsdf.inputs["Roughness"].default_value = 0.72
        links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    return _get_or_build("ER_KeywayDark", build)


def mat_aged_brass() -> bpy.types.Material:
    """Warm tarnished bronze/brass for driving gears, journal bushings, oil cups, and rivets."""
    def build(mat, nodes, links):
        out = nodes.new("ShaderNodeOutputMaterial")
        bsdf = nodes.new("ShaderNodeBsdfPrincipled")
        bsdf.inputs["Metallic"].default_value = 0.88
        bsdf.inputs["Roughness"].default_value = 0.32
        links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

        tc = nodes.new("ShaderNodeTexCoord")
        noise = nodes.new("ShaderNodeTexNoise")
        noise.inputs["Scale"].default_value = 11.0
        links.new(tc.outputs["Object"], noise.inputs["Vector"])

        mix_b = nodes.new("ShaderNodeMixRGB")
        mix_b.inputs["Color1"].default_value = srgb("#c29042")
        mix_b.inputs["Color2"].default_value = srgb("#78521f")
        links.new(noise.outputs["Fac"], mix_b.inputs["Fac"])

        ao = nodes.new("ShaderNodeAmbientOcclusion")
        ao.inputs["Distance"].default_value = 0.22
        mix_ao = nodes.new("ShaderNodeMixRGB")
        mix_ao.blend_type = "MULTIPLY"
        mix_ao.inputs["Fac"].default_value = 0.60
        links.new(mix_b.outputs["Color"], mix_ao.inputs["Color1"])
        links.new(ao.outputs["AO"], mix_ao.inputs["Color2"])
        links.new(mix_ao.outputs["Color"], bsdf.inputs["Base Color"])

        bevel = nodes.new("ShaderNodeBevel")
        bevel.samples = 4
        bevel.inputs["Radius"].default_value = 0.014
        links.new(bevel.outputs["Normal"], bsdf.inputs["Normal"])

    return _get_or_build("ER_AgedBrass", build)


def mat_oxidized_copper() -> bpy.types.Material:
    """Warm industrial copper piping & lubrication lines."""
    def build(mat, nodes, links):
        out = nodes.new("ShaderNodeOutputMaterial")
        bsdf = nodes.new("ShaderNodeBsdfPrincipled")
        bsdf.inputs["Base Color"].default_value = srgb("#a85d34")
        bsdf.inputs["Metallic"].default_value = 0.88
        bsdf.inputs["Roughness"].default_value = 0.34
        bevel = nodes.new("ShaderNodeBevel")
        bevel.samples = 4
        bevel.inputs["Radius"].default_value = 0.012
        links.new(bevel.outputs["Normal"], bsdf.inputs["Normal"])
        links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    return _get_or_build("ER_OxidizedCopper", build)


def mat_weathered_timber() -> bpy.types.Material:
    """Rich dark oiled industrial oak timber for waterwheel paddles, flume beams, and windmill spars."""
    def build(mat, nodes, links):
        out = nodes.new("ShaderNodeOutputMaterial")
        bsdf = nodes.new("ShaderNodeBsdfPrincipled")
        bsdf.inputs["Metallic"].default_value = 0.0
        bsdf.inputs["Roughness"].default_value = 0.66
        links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

        tc = nodes.new("ShaderNodeTexCoord")
        wave = nodes.new("ShaderNodeTexWave")
        wave.wave_type = "BANDS"
        wave.bands_direction = "X"
        wave.inputs["Scale"].default_value = 10.0
        wave.inputs["Distortion"].default_value = 4.5
        wave.inputs["Detail"].default_value = 6.0
        links.new(tc.outputs["Object"], wave.inputs["Vector"])

        mix_w = nodes.new("ShaderNodeMixRGB")
        mix_w.inputs["Color1"].default_value = srgb("#754926")
        mix_w.inputs["Color2"].default_value = srgb("#3e2411")
        links.new(wave.outputs["Fac"], mix_w.inputs["Fac"])

        ao = nodes.new("ShaderNodeAmbientOcclusion")
        ao.inputs["Distance"].default_value = 0.28
        mix_ao = nodes.new("ShaderNodeMixRGB")
        mix_ao.blend_type = "MULTIPLY"
        mix_ao.inputs["Fac"].default_value = 0.60
        links.new(mix_w.outputs["Color"], mix_ao.inputs["Color1"])
        links.new(ao.outputs["AO"], mix_ao.inputs["Color2"])
        links.new(mix_ao.outputs["Color"], bsdf.inputs["Base Color"])

        bump = nodes.new("ShaderNodeBump")
        bump.inputs["Strength"].default_value = 0.20
        bump.inputs["Distance"].default_value = 0.015
        links.new(wave.outputs["Fac"], bump.inputs["Height"])
        links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])

    return _get_or_build("ER_WeatheredTimber", build)


def mat_sail_canvas() -> bpy.types.Material:
    """Warm weathered khaki canvas / slatted vane for starter windmill sails."""
    def build(mat, nodes, links):
        out = nodes.new("ShaderNodeOutputMaterial")
        bsdf = nodes.new("ShaderNodeBsdfPrincipled")
        bsdf.inputs["Metallic"].default_value = 0.08
        bsdf.inputs["Roughness"].default_value = 0.76
        links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

        tc = nodes.new("ShaderNodeTexCoord")
        noise = nodes.new("ShaderNodeTexNoise")
        noise.inputs["Scale"].default_value = 14.0
        links.new(tc.outputs["Object"], noise.inputs["Vector"])

        mix_c = nodes.new("ShaderNodeMixRGB")
        mix_c.inputs["Color1"].default_value = srgb("#9e8b6b")
        mix_c.inputs["Color2"].default_value = srgb("#6e5d43")
        links.new(noise.outputs["Fac"], mix_c.inputs["Fac"])
        links.new(mix_c.outputs["Color"], bsdf.inputs["Base Color"])

    return _get_or_build("ER_SailCanvas", build)


def mat_masonry_stone() -> bpy.types.Material:
    """Dark wet industrial stone/concrete foundation for flumes, drill pits, and footings."""
    def build(mat, nodes, links):
        out = nodes.new("ShaderNodeOutputMaterial")
        bsdf = nodes.new("ShaderNodeBsdfPrincipled")
        bsdf.inputs["Metallic"].default_value = 0.0
        bsdf.inputs["Roughness"].default_value = 0.86
        links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

        tc = nodes.new("ShaderNodeTexCoord")
        vor = nodes.new("ShaderNodeTexVoronoi")
        vor.inputs["Scale"].default_value = 7.5
        links.new(tc.outputs["Object"], vor.inputs["Vector"])

        mix_s = nodes.new("ShaderNodeMixRGB")
        mix_s.inputs["Color1"].default_value = srgb("#45413b")
        mix_s.inputs["Color2"].default_value = srgb("#282522")
        links.new(vor.outputs["Distance"], mix_s.inputs["Fac"])

        ao = nodes.new("ShaderNodeAmbientOcclusion")
        ao.inputs["Distance"].default_value = 0.30
        mix_ao = nodes.new("ShaderNodeMixRGB")
        mix_ao.blend_type = "MULTIPLY"
        mix_ao.inputs["Fac"].default_value = 0.65
        links.new(mix_s.outputs["Color"], mix_ao.inputs["Color1"])
        links.new(ao.outputs["AO"], mix_ao.inputs["Color2"])
        links.new(mix_ao.outputs["Color"], bsdf.inputs["Base Color"])

        bevel = nodes.new("ShaderNodeBevel")
        bevel.samples = 4
        bevel.inputs["Radius"].default_value = 0.018
        links.new(bevel.outputs["Normal"], bsdf.inputs["Normal"])

    return _get_or_build("ER_MasonryStone", build)


def mat_water_foam(alpha: float = 0.86) -> bpy.types.Material:
    """Churning white-aqua water splash & flume foam crests."""
    def build(mat, nodes, links):
        out = nodes.new("ShaderNodeOutputMaterial")
        bsdf = nodes.new("ShaderNodeBsdfPrincipled")
        bsdf.inputs["Base Color"].default_value = srgb("#cde8ee")
        bsdf.inputs["Roughness"].default_value = 0.25
        bsdf.inputs["Alpha"].default_value = alpha
        links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    return _get_or_build(f"ER_WaterFoam_{int(alpha*100)}", build)


def mat_water_stream() -> bpy.types.Material:
    """Deep Factorio river-teal rippled water stream flowing inside the waterwheel flume."""
    def build(mat, nodes, links):
        out = nodes.new("ShaderNodeOutputMaterial")
        bsdf = nodes.new("ShaderNodeBsdfPrincipled")
        bsdf.inputs["Roughness"].default_value = 0.20
        bsdf.inputs["Alpha"].default_value = 0.94
        links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

        tc = nodes.new("ShaderNodeTexCoord")
        wave = nodes.new("ShaderNodeTexWave")
        wave.wave_type = "BANDS"
        wave.bands_direction = "X"
        wave.inputs["Scale"].default_value = 7.0
        wave.inputs["Distortion"].default_value = 5.5
        links.new(tc.outputs["Object"], wave.inputs["Vector"])

        mix_w = nodes.new("ShaderNodeMixRGB")
        mix_w.inputs["Color1"].default_value = srgb("#1b434d")
        mix_w.inputs["Color2"].default_value = srgb("#366c78")
        links.new(wave.outputs["Fac"], mix_w.inputs["Fac"])
        links.new(mix_w.outputs["Color"], bsdf.inputs["Base Color"])

        bump = nodes.new("ShaderNodeBump")
        bump.inputs["Strength"].default_value = 0.22
        bump.inputs["Distance"].default_value = 0.02
        links.new(wave.outputs["Fac"], bump.inputs["Height"])
        links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])

    return _get_or_build("ER_WaterStream", build)


def mat_ember_glow() -> bpy.types.Material:
    """Hot forged steel billet / ember glow inside active mechanical assembler anvil."""
    def build(mat, nodes, links):
        out = nodes.new("ShaderNodeOutputMaterial")
        bsdf = nodes.new("ShaderNodeBsdfPrincipled")
        bsdf.inputs["Base Color"].default_value = srgb("#ff6a14")
        bsdf.inputs["Roughness"].default_value = 0.4
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = srgb("#ff7b1c")
            bsdf.inputs["Emission Strength"].default_value = 4.2
        links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    return _get_or_build("ER_EmberGlow", build)
