#!/usr/bin/env python3
"""qwen4-local/claude-local-llm-guide.md 로 claude-local-llm-guide.html 을 다시 만든다.

사용법 (qwen4 폴더에서):
    python3 qwen4-local/build-guide-html.py

이 안내서에 쓰는 Markdown만 처리한다: 제목(#, ##, ###), 문단, 코드 블록,
표, 번호/글머리 목록(목록 안 코드 블록 포함), 인라인 코드, 굵게, 링크.
채팅 템플릿 전문은 qwen4-chat-template.jinja 에서 읽어 "실행" 절 앞에 접어서 넣는다.
"""
import html
import re
from datetime import date
from pathlib import Path

HERE = Path(__file__).resolve().parent
MD = HERE / "claude-local-llm-guide.md"
TEMPLATE = HERE / "qwen4-chat-template.jinja"
OUT = HERE.parent / "claude-local-llm-guide.html"
AUTHOR = "flatwhite"

# h2/h3 제목 → 목차와 링크에 쓸 id
SLUGS = {
    "동작 방식": "how", "파일 구성": "files", "준비": "prep", "실행": "run",
    "스크립트가 하는 일": "script", "설정 바꾸기": "examples", "문제 해결": "trouble",
    "다 쓴 뒤": "cleanup", "사용종료": "cleanup", "채팅 템플릿 바꾸기": "template", "모델 내려받기": "model",
    "설정 변경": "examples", "사용 종료": "cleanup", "채팅 템플릿 변경": "template",
}

STYLE = """\
  :root {
    color-scheme: light;
    --bg: #fbfaf8; --fg: #1f1e1c; --muted: #6b6862; --line: #e4e1db;
    --code-bg: #f1efea; --pre-bg: #1e1e1c; --pre-fg: #ecebe7; --accent: #b4532a;
  }
  * { box-sizing: border-box; }
  body {
    margin: 0; background: var(--bg); color: var(--fg);
    font: 16px/1.7 -apple-system, BlinkMacSystemFont, "Apple SD Gothic Neo", "Pretendard", "Noto Sans KR", sans-serif;
    word-break: keep-all; overflow-wrap: anywhere;
  }
  .wrap { display: grid; grid-template-columns: 220px minmax(0, 1fr); gap: 48px; max-width: 1120px; margin: 0 auto; padding: 48px 24px 96px; }
  nav { position: sticky; top: 32px; align-self: start; font-size: 14px; }
  nav p { margin: 0 0 8px; color: var(--muted); font-weight: 600; }
  nav a { display: block; padding: 4px 0; color: var(--muted); text-decoration: none; }
  nav a:hover { color: var(--accent); }
  main { min-width: 0; max-width: 780px; }
  h1 { font-size: 30px; line-height: 1.35; margin: 0 0 8px; }
  .byline { color: var(--muted); font-size: 14px; margin-bottom: 32px; }
  h2 { font-size: 22px; margin: 56px 0 12px; padding-top: 16px; border-top: 1px solid var(--line); }
  h3 { font-size: 17px; margin: 32px 0 8px; }
  p, ul, ol { margin: 0 0 14px; }
  li { margin: 4px 0; }
  a { color: var(--accent); }
  code { font: 0.88em/1.5 "SF Mono", Menlo, Consolas, monospace; background: var(--code-bg); padding: 1px 5px; border-radius: 4px; }
  pre { background: var(--pre-bg); color: var(--pre-fg); padding: 14px 16px; border-radius: 8px; overflow-x: auto; margin: 8px 0 18px; }
  pre code { background: none; padding: 0; color: inherit; font-size: 13.5px; }
  .c { color: #8f8b83; }
  table { width: 100%; border-collapse: collapse; margin: 8px 0 20px; font-size: 14.5px; }
  th, td { text-align: left; vertical-align: top; padding: 8px 10px; border-bottom: 1px solid var(--line); }
  th { font-weight: 600; color: var(--muted); white-space: nowrap; }
  td:first-child { white-space: nowrap; }
  details { margin: 8px 0 20px; }
  summary { cursor: pointer; color: var(--accent); font-weight: 600; }
  details pre { max-height: 480px; }
  @media (max-width: 860px) {
    .wrap { grid-template-columns: 1fr; gap: 0; }
    nav { position: static; margin-bottom: 24px; }
    td:first-child { white-space: normal; }
  }
  @media print { nav { display: none; } .wrap { display: block; } pre { white-space: pre-wrap; } }"""


def inline(text):
    out = []
    for part in re.split(r"(`[^`]+`)", text):
        if len(part) > 1 and part.startswith("`") and part.endswith("`"):
            out.append("<code>" + html.escape(part[1:-1], quote=False) + "</code>")
        else:
            part = html.escape(part, quote=False)
            part = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", part)
            part = re.sub(r"\[([^\]]+)\]\(([^)]+)\)", r'<a href="\2">\1</a>', part)
            out.append(part)
    return "".join(out)


def code_block(lang, body):
    rows = []
    for line in body:
        e = html.escape(line, quote=False)
        if lang in ("bash", "zsh"):  # 셸 주석을 흐리게
            m = re.match(r"^(\s*)(#.*)$", e)
            if m:
                e = m.group(1) + '<span class="c">' + m.group(2) + "</span>"
            else:
                e = re.sub(r"(\s)(# [^\"']*)$", r'\1<span class="c">\2</span>', e)
        rows.append(e)
    return "<pre><code>" + "\n".join(rows) + "</code></pre>"


def build():
    lines = MD.read_text(encoding="utf-8").split("\n")
    n = len(lines)
    out, nav = [], []

    def table(i):
        rows = []
        while i < n and lines[i].startswith("|"):
            rows.append([c.strip() for c in lines[i].strip().strip("|").split("|")])
            i += 1
        h = "<table>\n  <tr>" + "".join(f"<th>{inline(c)}</th>" for c in rows[0]) + "</tr>\n"
        for r in rows[2:]:
            h += "  <tr>" + "".join(f"<td>{inline(c)}</td>" for c in r) + "</tr>\n"
        return h + "</table>", i

    def listing(i):
        ordered = bool(re.match(r"^\d+\. ", lines[i]))
        pat = r"^\d+\. " if ordered else r"^- "
        items = []
        while i < n:
            if re.match(pat, lines[i]):
                items.append([re.sub(pat, "", lines[i])])
            elif lines[i].startswith("   ") or (
                lines[i] == "" and i + 1 < n
                and (lines[i + 1].startswith("   ") or re.match(pat, lines[i + 1]))
            ):
                items[-1].append(lines[i])
            else:
                break
            i += 1
        tag = "ol" if ordered else "ul"
        h = f"<{tag}>\n"
        for first, *rest in items:
            body, j = inline(first), 0
            while j < len(rest):
                s = rest[j].strip()
                if s.startswith("```"):
                    lang, buf, j = s[3:], [], j + 1
                    while not rest[j].strip().startswith("```"):
                        buf.append(rest[j][3:] if rest[j].startswith("   ") else rest[j])
                        j += 1
                    body += "\n" + code_block(lang, buf)
                elif s:
                    body += " " + inline(s)
                j += 1
            h += f"  <li>{body}</li>\n"
        return h + f"</{tag}>", i

    i = 0
    while i < n:
        line = lines[i]
        if line.startswith("# "):
            out.append(f"<h1>{inline(line[2:])}</h1>")
            out.append(f'<div class="byline">작성자 {AUTHOR} · {date.today().isoformat()}</div>')
            i += 1
        elif line.startswith("## "):
            title = line[3:]
            if title == "실행":
                tpl = TEMPLATE.read_text(encoding="utf-8").rstrip("\n")
                out.append("<details>\n<summary>템플릿 전문 (qwen4-chat-template.jinja)</summary>\n"
                           "<pre><code>" + html.escape(tpl, quote=False) + "</code></pre>\n</details>")
            sid = SLUGS.get(title, f"s{len(nav)}")
            nav.append((sid, title))
            out.append(f'<h2 id="{sid}">{inline(title)}</h2>')
            i += 1
        elif line.startswith("### "):
            title = line[4:]
            sid = SLUGS.get(title)
            out.append(f'<h3 id="{sid}">{inline(title)}</h3>' if sid else f"<h3>{inline(title)}</h3>")
            i += 1
        elif line.startswith("```"):
            lang, buf, i = line[3:], [], i + 1
            while not lines[i].startswith("```"):
                buf.append(lines[i])
                i += 1
            out.append(code_block(lang, buf))
            i += 1
        elif line.startswith("|"):
            h, i = table(i)
            out.append(h)
        elif re.match(r"^(- |\d+\. )", line):
            h, i = listing(i)
            out.append(h)
        elif not line.strip():
            i += 1
        else:
            buf = []
            while i < n and lines[i].strip() and not re.match(r"^(#|```|\||- |\d+\. )", lines[i]):
                buf.append(lines[i].strip())
                i += 1
            out.append("<p>" + inline(" ".join(buf)) + "</p>")

    nav_html = "<nav>\n  <p>목차</p>\n" + "".join(
        f'  <a href="#{sid}">{html.escape(t)}</a>\n' for sid, t in nav) + "</nav>"
    title = html.escape(lines[0][2:])
    body = "\n".join(out)
    OUT.write_text(f"""<!DOCTYPE html>
<html lang="ko">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="author" content="{AUTHOR}">
<meta name="color-scheme" content="light only">
<title>{title}</title>
<meta name="claude:search" content="Claude Code를 LM Studio에서 돌리는 로컬 모델 qwen4에 연결해 쓰는 방법을 정리한 한국어 설정 안내서. 설치, 모델 내려받기, 채팅 템플릿 설정, 실행 스크립트 설명, 환경 변수, 사전 허용 명령, 문제 해결을 다룬다. 왼쪽 목차가 있는 밝은 문서 페이지.">
<style>
{STYLE}
</style>
</head>
<body>
<div class="wrap">
{nav_html}
<main>
{body}
</main>
</div>
</body>
</html>
""", encoding="utf-8")
    print(f"{OUT.name} 생성 완료")


if __name__ == "__main__":
    build()
