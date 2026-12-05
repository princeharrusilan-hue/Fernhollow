"""Shared paths and helpers for the Fernhollow asset build scripts."""
import os, sys, json
from PIL import Image

_HERE = os.path.dirname(os.path.abspath(__file__))
# Point these at your unzipped Sunnyside World pack and the Aseprite character file.
PACK = os.environ.get("SUNNYSIDE_PACK", os.path.join(_HERE, "..", "..", "Sunnyside_World_ASSET_PACK_V2.1"))
ASSETS = PACK + "/Sunnyside_World_Assets"
GM = PACK + "/Sunnyside_World_Gamemaker"
ASE_FILE = os.environ.get("SUNNYSIDE_ASE", os.path.join(PACK, "sunnyside_world_chatacter_anim_human_v1.0.aseprite"))
OUT = os.environ.get("FERNHOLLOW_PROJECT", os.path.join(_HERE, ".."))
CACHE = os.path.join(_HERE, ".cache")
os.makedirs(CACHE, exist_ok=True)
T = 16

def out(*parts):
    p = os.path.join(OUT, *parts)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    return p

def tileset():
    return Image.open(ASSETS + "/Tileset/spr_tileset_sunnysideworld_16px.png").convert("RGBA")

def forest_tileset():
    return Image.open(ASSETS + "/Tileset/spr_tileset_sunnysideworld_forest_32px.png").convert("RGBA")

def hexc(s, a=255):
    s = s.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), a)

def pixels(im):
    return list(im.get_flattened_data()) if hasattr(im, "get_flattened_data") else list(im.getdata())

def trim(im):
    b = im.getbbox()
    return im.crop(b) if b else im

def save(im, *parts):
    p = out(*parts)
    im.save(p)
    return p

def res(*parts):
    """res:// path for a file inside the project"""
    return "res://" + "/".join(parts)
