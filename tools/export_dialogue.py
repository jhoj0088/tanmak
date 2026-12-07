"""게임 안의 대사를 전부 모아 docs/DIALOGUE.md 로 내보낸다.

사용법:  python tools/export_dialogue.py

스크립트(.gd)의 문자열 중 한글이 들어간 것을 함수(이벤트)별로 모은다.
대사를 고친 뒤 다시 돌리면 문서도 최신으로 바뀐다. 문서는 읽기용이고, 고칠 때는 원본 .gd 를 고친다.
"""
import os
import re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "docs", "DIALOGUE.md")

HANGUL = re.compile(r"[가-힣]")
STR = re.compile(r'"((?:[^"\\]|\\.)*)"')
FUNC = re.compile(r"^func (\w+)")
ROOM = re.compile(r'^\t"(\w+)": \{')
SPEAKER = re.compile(r"^([^:*\[\]'\"]{1,14}): (.*)$")

SECTIONS = [
    ("스토리", [
        ("프롤로그 + 1장 「집합과 명제의 방」 (5층)", "story/ch1.gd"),
        ("2장 「생명 실험실」 (4층)", "story/ch2.gd"),
        ("3층 휴식 + 3장 「단일광자 실험실」 (2층)", "story/ch3.gd"),
        ("4장 「기숙사 점호 시간의 악몽」", "story/ch4.gd"),
        ("5장 「천문대」 (옥상)", "story/ch5.gd"),
        ("6장 「완벽주의의 붕괴」 + 엔딩", "story/ch6.gd"),
        ("장마다 들르는 곳 (징검다리, 미술실, 음악실, 체육관, 급식실, 기숙사, 1층, 에필로그...)", "story/extra.gd"),
        ("공통 (저장 별, 나머지와의 이야기, 5층 이스터에그)", "story/common.gd"),
        ("절규 (만남, 장별 대사)", "story/junkyu.gd"),
    ]),
    ("절규의 물건", [("물건 설명과 돌려줄 때 대사", "data/junkyu.gd")]),
    ("휴대폰 메시지", [("메시지", "data/phone.gd")]),
    ("아이템", [("아이템 설명", "data/items.gd")]),
    ("전투", "scripts/battle/enemies"),
    ("조사 문구 (맵의 물건, 문, 표지판)", "data/rooms"),
]

# 전투 파일 이름 → 보여 줄 이름
ENEMY_NAMES = {
    "empty_set": "공집합", "venn": "벤 쌍둥이", "swan": "반례 (검은 백조)", "infinity": "무한대",
    "owl": "보스: KJ BIM", "redpen": "숨은 보스: GIL", "mirror": "거울 속의 나",
    "flies": "초파리 떼", "butterfly": "표본 나비", "virus": "바이러스", "enzyme": "효소 가위",
    "phage": "보스: 파지 T4", "photon": "광자", "prism": "프리즘", "lens": "보스: 렌즈 선생",
    "curry": "중간 보스: 카레 냄비", "alarm": "알람 시계", "washer": "세탁기", "jut": "보스: 주T",
    "meteor": "유성우", "lamp": "광해 가로등", "astro": "보스: 천문 선생", "trash": "휴지통",
    "core": "보스: 코어", "frog": "개구리 #7", "principal": "최종 보스: 교장", "exam": "시험지",
    "flask": "플라스크", "hakbu": "숨은 보스: 학생부 선생",
}
ENEMY_ORDER = ["empty_set", "venn", "swan", "infinity", "owl", "redpen", "mirror",
               "flies", "butterfly", "virus", "enzyme", "phage",
               "photon", "prism", "lens", "curry",
               "alarm", "washer", "jut",
               "meteor", "lamp", "astro",
               "trash", "core", "frog", "principal", "exam", "flask", "hakbu"]


def code_part(line: str) -> str:
    """줄에서 주석(#)을 뗀다. 문자열 안의 # 은 남긴다."""
    in_str = False
    esc = False
    for i, ch in enumerate(line):
        if esc:
            esc = False
        elif ch == "\\":
            esc = True
        elif ch == '"':
            in_str = not in_str
        elif ch == "#" and not in_str:
            return line[:i]
    return line


def unescape(s: str) -> str:
    s = s.replace('\\"', '"').replace("\\t", " ").strip()
    while s.endswith("\\n"):
        s = s[:-2]
    return s.replace("\\n", " / ")


def fmt(s: str) -> str:
    """한 줄을 마크다운으로. 말하는 사람은 굵게."""
    s = s.replace("|", "\\|")
    if s.startswith("*"):
        return "\\" + s          # 지문의 * 가 목록 기호로 읽히지 않게
    m = SPEAKER.match(s)
    if m:
        return "**%s**: %s" % (m.group(1), m.group(2))
    return s


# 전투 스크립트의 함수 이름 → 읽기 쉬운 이름
ENEMY_FUNCS = {
    "(맨 위)": "상수", "_init": "이름과 행동 메뉴", "setup": "준비", "intro": "등장",
    "flavor": "턴마다 나오는 지문", "bubble": "말풍선", "on_act": "행동을 골랐을 때",
    "not_yet_text": "아직 화해할 수 없을 때", "spare_text": "화해했을 때", "kill_text": "쓰러뜨렸을 때",
    "begin_attack": "공격", "update_attack": "공격", "_ask": "퀴즈",
}


def strings_of(line: str):
    return [unescape(x) for x in STR.findall(line) if HANGUL.search(x)]


def collect(path: str, group_re):
    """(묶음 이름, 줄 번호, [마크다운 줄...]) 목록."""
    groups = []
    cur = None
    in_memory = False
    lines = open(os.path.join(ROOT, path), encoding="utf-8").read().split("\n")
    for no, raw in enumerate(lines, 1):
        m = group_re.match(raw)
        if m:
            cur = (m.group(1), no, [])
            groups.append(cur)
            in_memory = False
        code = code_part(raw)
        if "memory(" in code:
            in_memory = True
        strs = strings_of(code)
        if strs:
            if cur is None:
                cur = ("(맨 위)", no, [])
                groups.append(cur)
            out = cur[2]
            if "choose(" in code and len(strs) >= 2:
                out.append("- **선택** %s → %s" % (fmt(strs[0]), " / ".join("「%s」" % o for o in strs[1:])))
            elif "card(" in code:
                out.append("- **[챕터 카드]** " + " · ".join(strs))
            elif "objective(" in code:
                out.append("- *목표: %s*" % strs[0])
            else:
                for s in strs:
                    out.append(("> " if in_memory else "- ") + fmt(s))
                    if in_memory:
                        out.append(">")
        if in_memory and code.strip().startswith("])"):
            in_memory = False
    return [g for g in groups if g[2]]


def emit_groups(md, path, groups, level="####", names=None):
    for name, no, body in groups:
        shown = names.get(name, name) if names else name
        md.append("%s %s · [%s:%d](../%s#L%d)" % (level, shown, os.path.basename(path), no, path, no))
        md.append("")
        # 회상(>) 덩어리 끝의 빈 인용 줄 정리
        cleaned = []
        for ln in body:
            if ln == ">" and (not cleaned or cleaned[-1] == ">"):
                continue
            cleaned.append(ln)
        while cleaned and cleaned[-1] == ">":
            cleaned.pop()
        prev_quote = False
        for ln in cleaned:
            is_quote = ln.startswith(">")
            if prev_quote != is_quote:
                md.append("")
            md.append(ln)
            prev_quote = is_quote
        md.append("")


def main():
    md = [
        "# 게임 안의 대사 전체",
        "",
        "`python tools/export_dialogue.py` 로 만든 문서다. 대사를 고친 뒤 다시 돌리면 최신으로 바뀐다.",
        "이 문서는 읽기용이다. 고칠 때는 각 제목 옆 링크의 원본 파일을 고친다.",
        "",
        "- **굵은 이름**: 말하는 사람 · `*` 로 시작: 지문 · 인용 상자: 기억(회상) 장면",
        "- **선택**: 플레이어가 고르는 선택지 · *목표*: 화면 왼쪽 위 목표 문장",
        "- `/` 는 전투 말풍선의 줄바꿈, `%d` · `%s` 는 게임이 숫자나 이름으로 채우는 자리",
        "- 한 이벤트 안에는 조건에 따라 갈리는 대사(살려 줬을 때, 이겼을 때 등)가 같이 들어 있다",
        "",
        "## 차례",
        "",
    ]
    for title, _ in SECTIONS:
        md.append("- [%s](#%s)" % (title, re.sub(r"[^\w가-힣 -]", "", title).strip().replace(" ", "-")))
    md.append("")

    for title, spec in SECTIONS:
        md.append("## " + title)
        md.append("")
        if spec == "scripts/battle/enemies":
            files = {os.path.splitext(f)[0] for f in os.listdir(os.path.join(ROOT, spec)) if f.endswith(".gd")}
            order = [e for e in ENEMY_ORDER if e in files] + sorted(files - set(ENEMY_ORDER))
            for e in order:
                path = "%s/%s.gd" % (spec, e)
                groups = collect(path, FUNC)
                if not groups:
                    continue
                md.append("### " + ENEMY_NAMES.get(e, e))
                md.append("")
                emit_groups(md, path, groups, names=ENEMY_FUNCS)
        elif spec == "data/rooms":
            for f in sorted(os.listdir(os.path.join(ROOT, "data"))):
                if f.startswith("rooms") and f.endswith(".gd"):
                    path = "data/" + f
                    groups = collect(path, ROOM)
                    if not groups:
                        continue
                    md.append("### " + f)
                    md.append("")
                    emit_groups(md, path, groups)
        else:
            for sub, path in spec:
                md.append("### " + sub)
                md.append("")
                emit_groups(md, path, collect(path, FUNC))

    open(OUT, "w", encoding="utf-8", newline="\n").write("\n".join(md).rstrip() + "\n")
    print("wrote", os.path.relpath(OUT, ROOT), "-", sum(1 for l in md if l.startswith(("- ", "> "))), "lines")


if __name__ == "__main__":
    main()
