"""Shared materials and mesh helpers for the placeholder assets.

One palette for every asset so materials are not duplicated and the colours
stay on the art direction: warm sandstone rock, snow and cool blues, orange
expedition gear. Run from the build scripts; not a standalone script.
"""
import bpy
import bmesh
from mathutils import Vector, noise

# Linear RGB base colours (Blender/glTF use linear values).
PALETTE = {
    "sandstone": (0.62, 0.30, 0.13),
    "sandstone_dark": (0.33, 0.15, 0.07),
    "rock_grey": (0.22, 0.19, 0.17),
    "snow": (0.85, 0.89, 0.95),
    "ice_blue": (0.38, 0.58, 0.78),
    "jacket_orange": (0.95, 0.32, 0.04),
    "pack_teal": (0.05, 0.22, 0.27),
    "trousers_charcoal": (0.07, 0.07, 0.08),
    "boot_brown": (0.15, 0.07, 0.03),
    "skin": (0.80, 0.52, 0.38),
    "helmet_white": (0.86, 0.86, 0.84),
    "rope_yellow": (0.90, 0.68, 0.05),
    "metal": (0.55, 0.56, 0.58),
    # Second pass (art upgrade): climber details.
    "jacket_deep": (0.62, 0.14, 0.02),
    "pack_teal_dark": (0.03, 0.13, 0.16),
    "pack_strap": (0.04, 0.05, 0.06),
    "rope_red": (0.60, 0.05, 0.04),
    "visor": (0.02, 0.05, 0.09),
    "lamp_glow": (1.0, 0.85, 0.55),
    "glove": (0.10, 0.09, 0.09),
    "glove_dark": (0.05, 0.045, 0.045),
    "trousers_patch": (0.11, 0.10, 0.10),
    "sole": (0.03, 0.03, 0.03),
    # Second pass: scenery. "cover" is the moss / snow on rock tops; Godot
    # recolours it per act (ActDefinition.cover_color).
    "cover": (0.16, 0.22, 0.07),
    "pine_needles": (0.035, 0.09, 0.04),
    "pine_needles_light": (0.07, 0.15, 0.05),
    "bark": (0.12, 0.06, 0.03),
    "ice": (0.45, 0.70, 0.88),
    "ice_deep": (0.16, 0.36, 0.58),
    "far_rock": (0.30, 0.22, 0.24),
    # Third pass (lighting and effects pass, Blender jobs): camp props.
    "tent_fabric": (0.72, 0.24, 0.04),
    "tent_dark": (0.10, 0.07, 0.06),
    "lantern_glass": (1.0, 0.80, 0.45),
    "stove_steel": (0.50, 0.50, 0.52),
    "gas_can": (0.08, 0.30, 0.22),
    # Lore props (Blender model plan, 22 Dec 2026): the summit register,
    # the Sent-Down Inn and the Apex expedition's tents.
    "tin_red": (0.48, 0.05, 0.03),
    "tin_rust": (0.22, 0.07, 0.03),
    "iron": (0.09, 0.085, 0.08),
    "register_label": (0.78, 0.70, 0.52),
    "cairn_stone": (0.20, 0.18, 0.17),
    "inn_stone": (0.30, 0.25, 0.20),
    "inn_plaster": (0.72, 0.64, 0.50),
    "inn_timber": (0.07, 0.04, 0.025),
    "inn_roof": (0.07, 0.075, 0.09),
    "inn_door": (0.16, 0.06, 0.03),
    "window_glow": (1.0, 0.62, 0.25),
    "sign_board": (0.03, 0.05, 0.04),
    "chalk": (0.88, 0.88, 0.84),
    "apex_teal": (0.0, 0.33, 0.36),
    "apex_white": (0.80, 0.84, 0.84),
    "apex_dark": (0.03, 0.05, 0.06),
    # Jeff (main climber, 23 Dec 2026), from his Forge turnaround sheet and
    # head study (concept_art/characters/jeff_*.png): a rust-orange jacket,
    # brown cargo trousers, dark gaiters, tan gloves, a canvas pack, a dark
    # beard and Orange's pick of a teal helmet with the headlamp.
    "jeff_jacket": (0.56, 0.13, 0.03),
    "jeff_jacket_deep": (0.30, 0.065, 0.016),
    "jeff_trousers": (0.10, 0.072, 0.048),
    "jeff_trousers_dark": (0.06, 0.044, 0.03),
    "jeff_gaiter": (0.055, 0.05, 0.065),
    "jeff_glove": (0.30, 0.24, 0.17),
    "jeff_pack": (0.16, 0.14, 0.11),
    "jeff_pack_dark": (0.085, 0.075, 0.06),
    "webbing": (0.035, 0.035, 0.04),
    "helmet_teal": (0.02, 0.36, 0.34),
    "shirt_teal": (0.015, 0.20, 0.20),
    "beard": (0.06, 0.035, 0.022),
    "eye": (0.02, 0.025, 0.04),
    "brass": (0.55, 0.36, 0.10),
    # Gerald the marmot (23 Dec 2026), from gerald_sheet.png and gerald_standing.png.
    "marmot_fur": (0.21, 0.075, 0.03),
    "marmot_crown": (0.11, 0.055, 0.03),
    "marmot_belly": (0.40, 0.25, 0.14),
    "marmot_dark": (0.08, 0.04, 0.025),
    "marmot_muzzle": (0.62, 0.55, 0.45),
    "biscuit": (0.62, 0.38, 0.12),
}

EMISSION = {"lamp_glow": 3.0, "lantern_glass": 4.0, "window_glow": 2.5}

ROUGHNESS = {"snow": 0.55, "metal": 0.35, "helmet_white": 0.4, "ice_blue": 0.3,
             "stove_steel": 0.4, "lantern_glass": 0.2, "tin_red": 0.55, "iron": 0.6,
             "apex_teal": 0.6, "apex_white": 0.6,
             "helmet_teal": 0.4, "brass": 0.35, "eye": 0.2}
METALLIC = {"brass": 0.9, "metal": 1.0, "stove_steel": 0.9, "tin_red": 0.3, "iron": 0.7}


def material(name: str) -> bpy.types.Material:
    """Return the shared material `mat_<name>`, creating it once."""
    mat_name = "mat_" + name
    mat = bpy.data.materials.get(mat_name)
    if mat:
        return mat
    mat = bpy.data.materials.new(mat_name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    r, g, b = PALETTE[name]
    bsdf.inputs["Base Color"].default_value = (r, g, b, 1.0)
    bsdf.inputs["Roughness"].default_value = ROUGHNESS.get(name, 0.85)
    bsdf.inputs["Metallic"].default_value = METALLIC.get(name, 0.0)
    if name in EMISSION:
        bsdf.inputs["Emission Color"].default_value = (r, g, b, 1.0)
        bsdf.inputs["Emission Strength"].default_value = EMISSION[name]
    mat.diffuse_color = (r, g, b, 1.0)
    return mat


def material_vc(name: str) -> bpy.types.Material:
    """Like material(), but the base colour is multiplied by the mesh's
    "Col" colour attribute (baked shading and strata). glTF exports the
    attribute as COLOR_0; Godot multiplies it into the albedo, so the
    material's own colour (which Godot recolours per act) stays the base.
    """
    mat_name = "mat_" + name
    mat = bpy.data.materials.get(mat_name)
    if mat and mat.get("vc"):
        return mat
    mat = material(name)
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    attr = nt.nodes.new("ShaderNodeVertexColor")
    attr.layer_name = "Col"
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.blend_type = "MULTIPLY"
    mix.inputs["Factor"].default_value = 1.0
    r, g, b, _ = bsdf.inputs["Base Color"].default_value
    mix.inputs[6].default_value = (r, g, b, 1.0)
    nt.links.new(attr.outputs["Color"], mix.inputs[7])
    nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
    mat["vc"] = True
    return mat

def reset_scene() -> None:
    """Start from an empty file (no default cube, camera or light)."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = "METRIC"


def assign(obj: bpy.types.Object, mat_name: str) -> bpy.types.Object:
    obj.data.materials.clear()
    obj.data.materials.append(material(mat_name))
    return obj


def link(obj: bpy.types.Object, parent: bpy.types.Object | None = None) -> bpy.types.Object:
    if obj.name not in bpy.context.scene.collection.objects:
        bpy.context.scene.collection.objects.link(obj)
    if parent is not None:
        obj.parent = parent
    return obj


def mesh_object(name: str, bm: bmesh.types.BMesh) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    link(obj)
    return obj


def shade_flat(obj: bpy.types.Object) -> None:
    for poly in obj.data.polygons:
        poly.use_smooth = False


def shade_smooth(obj: bpy.types.Object) -> None:
    for poly in obj.data.polygons:
        poly.use_smooth = True


def rocky_block(name: str, size: Vector, subdiv: int, strength: float, seed: float,
                flat_bottom: bool = True, flat_back: bool = False) -> bpy.types.Object:
    """A box subdivided and pushed around with noise: faceted stylised rock.

    The mesh origin is at the bottom centre. Bottom (and optionally back) faces
    stay flat so pieces sit and snap cleanly.
    """
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=subdiv, use_grid_fill=True)
    for v in bm.verts:
        v.co.x *= size.x
        v.co.y *= size.y
        v.co.z = (v.co.z + 0.5) * size.z
    for v in bm.verts:
        p = v.co * 0.9 + Vector((seed, seed * 1.7, seed * 0.3))
        n = noise.noise_vector(p) + noise.noise_vector(p * 2.7) * 0.45
        d = Vector((n.x, n.y, n.z * 0.6)) * strength
        if flat_bottom and v.co.z < 1e-4:
            d.z = 0.0
        if flat_back and v.co.y > size.y / 2 - 1e-4:
            d.y = 0.0
        v.co += d
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    obj = mesh_object(name, bm)
    shade_flat(obj)
    return obj


def apply_transforms(obj: bpy.types.Object) -> None:
    bpy.context.view_layer.objects.active = obj
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)


def triangle_count(objects) -> int:
    total = 0
    for obj in objects:
        if obj.type == "MESH":
            total += sum(len(p.vertices) - 2 for p in obj.data.polygons)
    return total


def export_glb(path: str, objects) -> None:
    """Export only the given objects as a binary glTF (+Y up, for Godot)."""
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    for o in objects:
        o.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
    )
