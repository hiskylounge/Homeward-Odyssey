"""Compare the six-voyage game data with the supplied Office files, without editing either.

Run with python-docx and openpyxl installed:
    python verify_source.py script_v8.docx master_v9.xlsx journal_v6.xlsx
"""
import argparse
import json
from pathlib import Path

import docx
import openpyxl


def read_rows(path, name):
    workbook = openpyxl.load_workbook(path, data_only=True, read_only=True)
    try:
        return list(workbook[name].values)
    finally:
        workbook.close()


def check(actual, expected, where):
    if actual != expected:
        raise ValueError(f"{where}: game={actual!r}, original={expected!r}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ("script", "master", "journal"):
        parser.add_argument(key, type=Path)
    args = parser.parse_args()
    source = Path(__file__).resolve().parents[2] / "game/data/campaign/substories018.json"
    events = json.loads(source.read_text(encoding="utf-8"))
    master = {r[0]: r for r in read_rows(args.master, "1-2막_2단계개입_DB")}
    logs = read_rows(args.journal, "서브스토리_일지_1-3막")
    script = [p.text for p in docx.Document(args.script).paragraphs]
    total = 0
    for code, event in events.items():
        row = master[code]
        if code in ("S02", "S05", "S17"):
            start = next(i for i, line in enumerate(script) if line.startswith(code + "."))
            block = "\n".join(script[start:start + 13])
            for col in (3, 6, 7, 8, 9, 10, 11, 14, 15):
                if row[col] not in block:
                    raise ValueError(f"{code} v8/v9 mismatch in column {col+1}")
        for col, key in ((3, "name"), (6, "intro"), (7, "setting"), (8, "reveal"), (15, "feedback")):
            check(event[key], row[col], f"{code} {key}")
        ways = event["ways"]
        if row[7].startswith("①"):
            check(len(ways), 2, code)
            actions = [f"{w['label']}({w['tag']})" for w in ways]
            check("① " + " / ② ".join(actions), row[7], f"{code} approach")
        else:
            check(ways, [], code)
        endings = row[14].split(" / ")
        check(len(event["choices"]), len(endings), code)
        entries = [r for r in logs if r[1] == code]
        check(len(entries), len(endings), f"{code} journal")
        for index, choice in enumerate(event["choices"]):
            letter = "ABC"[index]
            action = f"{letter}. {choice['label']} ({choice['tag']})"
            check(action, row[9 + index], f"{code} {letter}")
            check(choice["after"], endings[index].split("): ", 1)[-1], f"{code} outcome")
            check(choice["log"], entries[index][6], f"{code} journal {letter}")
            total += 1
    check((len(events), total), (14, 36), "coverage")
    print("14 stories, 36 outcomes and journals, 27 script fields verified.")


if __name__ == "__main__":
    main()
