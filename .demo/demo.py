#!/usr/bin/env python3
"""Drive the actual GymTracker SwiftUI app on a clean Duo simulator."""
import csv, json, os, re, subprocess, sys, tempfile, time, traceback
from pathlib import Path

duo, udid, bundle, output = sys.argv[1:]
out = Path(output)
scratch = out.parent / "demo-driver-state"
out.mkdir(parents=True, exist_ok=True)
scratch.mkdir(exist_ok=True)
transcript = out / "coverage.jsonl"
tab_index = {n:i for i,n in enumerate(["Home","Workout","Plan","History","Progress","Settings"])}

def invoke(*args):
    # CoreSimulator may spawn a long-lived process that inherits output FDs.
    # A temp file allows wait() to complete without waiting for pipe EOF.
    command=list(map(str,args))
    with tempfile.TemporaryFile(mode="w+b") as log:
        result=subprocess.run(command,stdin=subprocess.DEVNULL,stdout=log,stderr=subprocess.STDOUT,timeout=120)
        log.seek(0)
        output=log.read().decode("utf-8",errors="replace").strip()
    if result.returncode:
        raise subprocess.CalledProcessError(result.returncode,command,output=output)
    return output
def sh(*args): return invoke(duo,*args)
def sim(*args): return invoke("xcrun","simctl",*args)
def state(): return json.loads(sh("state"))
def pause(seconds=.55): time.sleep(seconds)
def tap(x,y): sh("tap",round(x),round(y)); pause()
def grab(file): sh("screenshot",file); return state()
def report(**data):
    print(json.dumps(data),flush=True)
    with transcript.open("a") as f: f.write(json.dumps(data)+"\n")
def shot(name,*expected, cover=False):
    screen=grab(out/(name+".png"))
    if not cover:
        assert screen["activeScreen"] == "inner" and screen["hingeAngle"] >= 170, screen
    lines=ocr(out/(name+".png"))
    if expected:
        blob=normalize(" ".join(r[0] for r in lines))
        for term in expected:
            if normalize(term) not in blob:
                (out/(name+".png")).rename(out/("unverified-"+name+".png"))
                raise RuntimeError(f"Expected {term!r}: {lines}")
    report(capture=name,display=screen["activeScreen"],orientation=screen["orientation"],text=[r[0] for r in lines])
def normalize(t): return re.sub(r"[^a-z0-9]+"," ",t.lower()).strip()
def ocr(file):
    s=invoke("tesseract",file,"stdout","-l","eng","--psm","11","tsv")
    groups={}
    for r in csv.DictReader(s.splitlines(),delimiter="\t"):
        if not (r.get("text") or "").strip(): continue
        key=tuple(r[k] for k in ("block_num","par_num","line_num"))
        groups.setdefault(key,[]).append((r["text"],*[int(r[c]) for c in ("left","top","width","height")]))
    all=[]
    for g in groups.values():
        for i in range(len(g)):
            for j in range(i+1,len(g)+1):
                t=g[i:j]
                left=min(r[1] for r in t); right=max(r[1]+r[3] for r in t)
                top=min(r[2] for r in t); bottom=max(r[2]+r[4] for r in t)
                all.append((" ".join(r[0] for r in t),left,top,right,bottom))
    return all
def visible(label,region=None,exact=True):
    file=scratch/"current.png"
    s=grab(file)
    w,h=s["sizePoints"]
    key=normalize(label)
    candidates=[]
    for t,l,u,r,b in ocr(file):
        nt=normalize(t)
        if not (nt==key if exact else (key in nt)): continue
        x=(l+r)/6
        y=(u+b)/6
        if not (0<=x<=w and 0<=y<=h):continue
        if region and not (region[0]<=x<=region[2] and region[1]<=y<=region[3]): continue
        candidates.append((x,y,t))
    return candidates
def locate(label,region=None,exact=True):
    found=visible(label,region,exact)
    if found: return found[0][:2]
    raise RuntimeError(f"Cannot find {label!r}, region={region}")
def click(label,region=None,exact=True): tap(*locate(label,region,exact))
def optional(label,region=None,exact=True):
    found=visible(label,region,exact)
    if not found: return False
    tap(*found[0][:2]);return True
def tab(n):
    s=state()
    w,h=s["sizePoints"]
    assert s["activeScreen"] == "inner" and w>h,(n,s)
    tap(w-48,h-304+50*tab_index[n])
def grow():
    sh("open","--duration",1.5);sh("rotate","landscape");pause(1.5)
def shrink():
    sh("close","--duration",1.5);sh("rotate","portrait");pause(1.5)
def launch(seed=False):
    try: sim("terminate",udid,bundle)
    except subprocess.SubprocessError: pass
    subprocess.run(["xcrun","simctl","launch",udid,bundle],env={**os.environ,"SIMCTL_CHILD_GYMTRACKER_DEMO_SEED":"1" if seed else "0"},check=True)
    pause(2.5)
def chapter(name, action):
    try:
        action()
    except Exception as e:
        traceback.print_exc()
        report(chapter=name,outcome="partial",error=str(e)[:300],command_output=str(getattr(e,"output",""))[:700])
        try: grab(out/("diagnostic-"+name+".png"))
        except Exception: pass
        return
    report(chapter=name,outcome="completed")
def wscroll(direction=1,x=245):
    sh("swipe",x,555 if direction>0 else 220,x,230 if direction>0 else 550,"--duration",.40)
    pause()
def dismiss_if_present():
    if not optional("Cancel"): optional("Done")
def empty():
    shot("01-home-first-launch","Ready for your workout")
    click("Start Workout")
    shot("02-workout-empty","Pick your first exercise","Add Exercise")
    shrink()
    shot("03-workout-folded","Add Exercise",cover=True)
    grow()
def picker():
    tab("Workout")
    click("Add Exercise")
    shot("05-exercise-library","Select Exercise","Bench Press")
    # The Custom sheet is a secondary action; safely cancel back to the picker.
    if optional("Custom"):
        shot("06-custom-exercise","Exercise name")
        click("Cancel")
    click("Bench Press")
    if optional("Add to Workout"):
        pass
    shot("07-set-editor","Last Workout","Add Set")
def session():
    xw,yw=locate("Weight",(0,90,600,325))
    xr,yr=locate("Reps",(0,90,600,325))
    tap(xw,yw+34)
    # On an active numeric keypad, each key is visible and coordinates are resolved from pixels.
    w,h=state()["sizePoints"]
    zone=(0,h*0.53,w,h)
    for d in "190":
        click(d,zone)
    shot("08-numeric-entry","Bench Press")
    shrink()
    shot("09-mid-set-folded","190",cover=True)
    grow()
    # Confirm typed value survives without entering it again.
    shot("10-mid-set-unfolded","190")
    x,y=locate("Reps",(0,80,600,315))
    tap(x,y+34)
    w,h=state()["sizePoints"]
    click("8",(0,h*.53,w,h))
    optional("Done",(0,300,w,h))
    for _ in range(2):
        if optional("Finish Workout"): break
        wscroll()
    shot("11-workout-summary","Done")
    click("Done")
def plan():
    tab("Plan")
    shot("12-plan","Preset Splits","Add to Workout")
    if not optional("Create Custom Plan"):
        for _ in range(3):
            wscroll()
            if optional("Create Custom Plan"): break
    shot("13-plan-builder","Search exercises")
    click("Cancel")
    # Loading a preset is isolated to the simulator's active draft.
    if optional("Add to Workout"):
        shot("14-plan-applied","Add Set")
def history():
    tab("History")
    shot("15-history","History","Sample Push Day")
    click("Sample Push Day")
    shot("16-history-detail","Bench Press")
    # Toolbar uses icons. Accessibility IDs are preferred when AXe is available;
    # the right-hand detail buttons stay at the title bar in the inner layout.
    try:
        sh("tap","--label","Edit workout");pause()
    except subprocess.SubprocessError:
        w,h=state()["sizePoints"]
        tap(w-67,52)
    shot("17-history-edit","Notes")
    click("Cancel")
def progress():
    tab("Progress")
    optional("Bench Press",(0,40,350,600))
    shot("18-progress","Bench Press","Current Best")
def settings():
    tab("Settings")
    shot("19-settings","Weight unit","Export CSV")
    if optional("Dark"):
        shot("20-dark-mode","Export CSV")
        optional("Light")
    click("Export CSV")
    shot("21-export-csv")
def main():
    launch()
    # Match the previously verified launch-before-fold order.
    grow()
    grab(out/"00-first-launch-inner.png")
    chapter("first-launch",empty)
    launch(seed=True)
    tab("Home")
    chapter("populated-home",lambda:shot("04-home-training","Sample Push Day","Strength Progress"))
    # Save an independent overview sweep before any modal or numeric entry.
    for tab_name in tab_index:
        def overview(name=tab_name):
            tab(name)
            shot(f"90-overview-{name.lower()}")
        chapter("overview-"+tab_name.lower(), overview)
    chapter("workout-picker-and-last-sets",picker)
    chapter("logging-folding-and-saving",session)
    # A relaunch reliably closes any open sheets after a partial chapter, preserving its draft.
    launch(seed=True)
    chapter("plans",plan)
    launch(seed=True)
    chapter("history",history)
    launch(seed=True)
    chapter("progress",progress)
    chapter("settings-and-export",settings)
if __name__=="__main__":
    main()
