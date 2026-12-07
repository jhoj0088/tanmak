"""대사 편집기와 게임 코드를 잇는 도구.

  python tools/dialogue_sync.py export              # docs/dialogue_lines.json 을 만든다 (대사 편집 페이지가 읽는 파일)
  python tools/dialogue_sync.py apply edits.json    # 편집 페이지에서 고친 대사를 원본 .gd 파일에 넣는다

export
  tools/export_dialogue.py 와 같은 파일들(이야기, 절규 물건, 휴대폰, 아이템, 전투, 맵 조사 문구, 전투 공통)에서
  한글이 든 문자열을 모두 모은다. 한 줄마다 id 와 자리(파일, 줄 번호, 그 줄에서 몇 번째 문자열인지)를 붙인다.
  id 는 자리와 원래 글로 만든 짧은 해시라서, 코드가 바뀌면 바뀐다. 고친 것을 넣은 뒤에는 다시 export 한다.

apply
  edits.json = [{"id", "f", "l", "k", "orig", "text"}, ...]  (편집 페이지가 저장한 것과 같은 모양)
  1. f 파일의 l 번째 줄에서 k 번째 한글 문자열이 orig 와 같으면 그 자리를 text 로 바꾼다.
     줄이 밀렸으면 파일 안에서 orig 와 똑같은 문자열이 하나뿐일 때 그것을 바꾼다. 둘 이상이거나 없으면 건너뛰고 알려 준다.
  2. 맵 문구(data/rooms_*.gd)는 tools/world.py 가 만드는 파일이라, 원본도 같이 고친다:
     tools/world.py 의 문자열 → tools/rooms_base.json 의 문자열 → 둘 다 없으면 tools/text_overrides.json 에 적는다
     (world.py 가 마지막에 이 표대로 바꿔 쓴다). 그래서 world.py 를 다시 돌려도 고친 대사가 남는다.
  3. 끝나면 export 와 docs/DIALOGUE.md 를 다시 만든다.
"""
import ast
import hashlib
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import export_dialogue as ed  # noqa: E402

OUT = os.path.join(ROOT, "docs", "dialogue_lines.json")
OVERRIDES = os.path.join(HERE, "text_overrides.json")
STR = re.compile(r'"((?:[^"\\]|\\.)*)"')
HANGUL = re.compile(r"[가-힣]")
EXTRA = [("전투 공통 (전투 화면의 안내 문구)", "scripts/battle/battle.gd")]


# ------------------------------------------------------------------ GDScript 문자열 <-> 글
def decode(raw: str) -> str:
    out, i = [], 0
    while i < len(raw):
        ch = raw[i]
        if ch == "\\" and i + 1 < len(raw):
            nx = raw[i + 1]
            out.append({"n": "\n", "t": "\t", '"': '"', "\\": "\\", "'": "'"}.get(nx, "\\" + nx))
            i += 2
        else:
            out.append(ch)
            i += 1
    return "".join(out)


def encode(text: str) -> str:
    return text.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n").replace("\t", "\\t")


def literals(line: str):
    """줄의 코드 부분에서 한글이 든 문자열들: [(시작, 끝, raw)] (따옴표 포함 자리)"""
    code = ed.code_part(line)
    return [(m.start(), m.end(), m.group(1)) for m in STR.finditer(code) if HANGUL.search(m.group(1))]


def kind_of(code: str, in_memory: bool, k: int, n: int) -> str:
    if "choose(" in code and n >= 2:
        return "질문" if k == 0 else "선택지"
    if "card(" in code:
        return "챕터 카드"
    if "objective(" in code:
        return "목표"
    return "기억" if in_memory else ""


def make_id(f, l, k, raw):
    return hashlib.sha1(("%s:%d:%d:%s" % (f, l, k, raw)).encode()).hexdigest()[:12]


# ------------------------------------------------------------------ export
def collect(path, group_re, names=None):
    groups, cur, in_memory = [], None, False
    lines = open(os.path.join(ROOT, path), encoding="utf-8").read().split("\n")
    for no, line in enumerate(lines, 1):
        m = group_re.match(line)
        if m:
            nm = m.group(1)
            cur = {"name": (names or {}).get(nm, nm), "f": path, "l": no, "items": []}
            groups.append(cur)
            in_memory = False
        code = ed.code_part(line)
        if "memory(" in code:
            in_memory = True
        lits = literals(line)
        if lits:
            if cur is None:
                cur = {"name": (names or {}).get("(맨 위)", "(맨 위)"), "f": path, "l": no, "items": []}
                groups.append(cur)
            for k, (_, _, raw) in enumerate(lits):
                item = {"id": make_id(path, no, k, raw), "l": no, "k": k, "t": decode(raw)}
                kd = kind_of(code, in_memory, k, len(lits))
                if kd:
                    item["kind"] = kd
                cur["items"].append(item)
        if in_memory and code.strip().startswith("])"):
            in_memory = False
    return [g for g in groups if g["items"]]


def export():
    sections = []
    for title, spec in ed.SECTIONS + EXTRA:
        sec = {"title": title, "subs": []}
        if spec == "scripts/battle/enemies":
            files = {os.path.splitext(f)[0] for f in os.listdir(os.path.join(ROOT, spec)) if f.endswith(".gd")}
            for e in [e for e in ed.ENEMY_ORDER if e in files] + sorted(files - set(ed.ENEMY_ORDER)):
                gs = collect("%s/%s.gd" % (spec, e), ed.FUNC, ed.ENEMY_FUNCS)
                if gs:
                    sec["subs"].append({"title": ed.ENEMY_NAMES.get(e, e), "groups": gs})
        elif spec == "data/rooms":
            for f in sorted(os.listdir(os.path.join(ROOT, "data"))):
                if f.startswith("rooms") and f.endswith(".gd"):
                    gs = collect("data/" + f, ed.ROOM)
                    if gs:
                        sec["subs"].append({"title": f, "groups": gs})
        elif isinstance(spec, str):
            sec["subs"].append({"title": title, "groups": collect(spec, ed.FUNC)})
        else:
            for sub, path in spec:
                sec["subs"].append({"title": sub, "groups": collect(path, ed.FUNC)})
        sections.append(sec)
    n = sum(len(g["items"]) for s in sections for u in s["subs"] for g in u["groups"])
    data = {"count": n, "sections": sections}
    with open(OUT, "w", encoding="utf-8", newline="\n") as fp:
        json.dump(data, fp, ensure_ascii=False, separators=(",", ":"))
    print("wrote", os.path.relpath(OUT, ROOT), "-", n, "lines")
    return data


# ------------------------------------------------------------------ apply
def patch_gd(path, l, k, orig, text):
    full = os.path.join(ROOT, path)
    lines = open(full, encoding="utf-8").read().split("\n")

    def put(no, s, e):
        line = lines[no - 1]
        lines[no - 1] = line[:s] + '"' + encode(text) + '"' + line[e:]

    lits = literals(lines[l - 1]) if 0 < l <= len(lines) else []
    if k < len(lits) and decode(lits[k][2]) == orig:
        put(l, lits[k][0], lits[k][1])
    else:
        hits = [(no, s, e) for no, line in enumerate(lines, 1) for s, e, raw in literals(line) if decode(raw) == orig]
        if len(hits) != 1:
            return "자리를 못 찾음 (같은 글 %d곳)" % len(hits)
        put(*hits[0])
    open(full, "w", encoding="utf-8", newline="\n").write("\n".join(lines))
    return None


def patch_world(orig, text):
    """tools/world.py 의 파이썬 문자열 중 값이 orig 인 것을 모두 바꾼다. 바꾼 개수를 돌려준다."""
    p = os.path.join(HERE, "world.py")
    src = open(p, encoding="utf-8").read()
    lines = src.split("\n")
    spans = []
    for node in ast.walk(ast.parse(src)):
        if isinstance(node, ast.Constant) and node.value == orig and node.lineno == node.end_lineno:
            b = lines[node.lineno - 1].encode("utf-8")
            s = len(b[:node.col_offset].decode("utf-8"))
            e = len(b[:node.end_col_offset].decode("utf-8"))
            spans.append((node.lineno, s, e))
    for no, s, e in sorted(spans, reverse=True):
        line = lines[no - 1]
        lines[no - 1] = line[:s] + json.dumps(text, ensure_ascii=False) + line[e:]
    if spans:
        open(p, "w", encoding="utf-8", newline="\n").write("\n".join(lines))
    return len(spans)


def patch_base(orig, text):
    p = os.path.join(HERE, "rooms_base.json")
    src = open(p, encoding="utf-8").read()
    a = json.dumps(orig, ensure_ascii=False)
    n = src.count(a)
    if n:
        open(p, "w", encoding="utf-8", newline="\n").write(src.replace(a, json.dumps(text, ensure_ascii=False)))
    return n


def add_override(orig, text):
    ov = json.load(open(OVERRIDES, encoding="utf-8")) if os.path.exists(OVERRIDES) else {}
    # 이미 다른 글로 바꿔 둔 것을 또 고친 경우: 맨 처음 글에서 새 글로
    for k, v in list(ov.items()):
        if v == orig:
            ov[k] = text
            break
    else:
        ov[orig] = text
    json.dump(ov, open(OVERRIDES, "w", encoding="utf-8", newline="\n"), ensure_ascii=False, indent=1)


def apply(edits_path):
    edits = json.load(open(edits_path, encoding="utf-8"))
    done, failed = [], []
    for e in edits:
        orig, text = e["orig"], e["text"]
        if orig == text:
            continue
        err = patch_gd(e["f"], int(e["l"]), int(e["k"]), orig, text)
        if err:
            failed.append((e, err))
            continue
        where = e["f"]
        if e["f"].startswith("data/rooms"):
            n = patch_world(orig, text) or patch_base(orig, text)
            if not n:
                add_override(orig, text)
                where += " (+ text_overrides.json)"
            else:
                where += " (+ world.py/rooms_base.json)"
        done.append((e, where))
    for e, where in done:
        print("고침  %s:%s  %s" % (where, e["l"], e["text"][:40].replace("\n", " / ")))
    for e, err in failed:
        print("실패  %s:%s  %s  -- %s" % (e["f"], e["l"], e["orig"][:40], err))
    print("고침 %d, 실패 %d" % (len(done), len(failed)))
    export()
    ed.main()
    return done, failed


if __name__ == "__main__":
    if len(sys.argv) >= 2 and sys.argv[1] == "export":
        export()
    elif len(sys.argv) >= 3 and sys.argv[1] == "apply":
        apply(sys.argv[2])
    else:
        print(__doc__)
