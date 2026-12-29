"""Fetch selected CC0 assets into a non-shipping staging folder. No plug-ins or scripts."""
import argparse
import concurrent.futures
import hashlib
import json
from pathlib import Path
import subprocess
from urllib.parse import urlsplit

ROOT = Path(__file__).resolve().parents[1]
STAGE = ROOT/"build"/"poly"
UA = "GlassTide/2.1 (https://github.com/alan001561/Wanwei_GT-Public)"
MODELS = ("chinese_tea_table tea_set_01 wooden_barrels_01 rock_moss_set_01 fern_02 ceramic_pot "
          "yellow_onion wooden_bowl_01 carved_wooden_plate ceramic_vase_03 brass_pot_01 "
          "brass_diya_lantern antique_ceramic_vase_01 barrel_03 island_tree_01 "
          "jacaranda_tree shrub_03 shrub_04 shrub_sorrel_01 grass_bermuda_01 flower_empodium "
          "flower_gazania pine_sapling_small fir_sapling").split()
SURFACES = ["seaworn_stone_tiles","rock_face_03","patterned_slate_tiles","rock_pitted_mossy","dark_wooden_planks"]


def download(url,out,record=None):
    parsed=urlsplit(url)
    if parsed.scheme!="https" or parsed.hostname not in {"api.polyhaven.com","dl.polyhaven.org"}:
        raise ValueError(url)
    if not out.resolve().is_relative_to(STAGE.resolve()):
        raise ValueError(out)
    out.parent.mkdir(parents=True,exist_ok=True)
    def valid(p):
        return p.is_file() and (record is None or (p.stat().st_size==record["size"] and
               hashlib.md5(p.read_bytes(),usedforsecurity=False).hexdigest()==record["md5"]))
    if valid(out):
        return
    part=out.with_suffix(out.suffix+".partial")
    subprocess.run(["curl","-sS","-f","--retry","2","--max-time","150",
                    "-A",UA,"-o",str(part),url],check=True)
    if not valid(part):
        raise ValueError("unverified "+str(out))
    part.replace(out)


def fetch(spec):
    name,load=spec
    try:
        cache=STAGE/"meta"/(name+".json")
        download("https://api.polyhaven.com/files/"+name,cache)
        data=json.loads(cache.read_bytes())
        if name in MODELS:
            item=data["gltf"]["1k"]["gltf"]
            files={name+".gltf":item,**item.get("include",{})}
        else:
            files={typ+".jpg":data[typ]["1k"]["jpg"] for typ in ("Diffuse","nor_gl","Rough")}
        size=sum(f["size"] for f in files.values())
        if size>80*1024**2:
            return f"{name} too heavy ({size//1024} KiB)"
        if load:
            for fragment,entry in files.items():
                download(entry["url"],STAGE/name/fragment,entry)
        return f"{name} {size//1024} KiB {len(files)} files "+("verified" if load else "available")
    except (KeyError,ValueError,OSError,subprocess.SubprocessError) as error:
        return f"{name} unavailable: {error}"


if __name__=="__main__":
    cli=argparse.ArgumentParser()
    cli.add_argument("--fetch",action="store_true")
    cli.add_argument("names",nargs="*")
    args=cli.parse_args()
    chosen=args.names or MODELS+SURFACES
    if set(chosen)-set(MODELS+SURFACES):
        cli.error("Only curated entries are accepted.")
    with concurrent.futures.ThreadPoolExecutor(max_workers=3) as pool:
        for message in pool.map(fetch,[(n,args.fetch) for n in chosen]):
            print(message,flush=True)
