#!/usr/bin/env python3
"""Merge OpenSpec deltas into a living spec and prove each scenario has passing tests.

Subcommands (run as `python3 -I spec-coverage.py <subcommand>`):
  effective --living DIR [--change DIR ...] [--out DIR]
  merge     --living DIR --change DIR
  check     --spec DIR [--config FILE] [--sources GLOB...] [--reports FILE...]
            [--not-before EPOCH]
  clean     (--config FILE | --reports FILE...)

Spec directories hold `<capability>/spec.md`; a change folder holds
`specs/<capability>/spec.md` deltas. A change folder whose `specs/` holds only a
`stories.md` has no capability deltas: effective and merge do nothing for it.
`check` refuses (exit 2) a report file with more than one hard link, before parsing it.
Standard library only (needs Python 3.11 for tomllib).
"""
import argparse
import fnmatch
import os
import re
import sys
import tempfile
try:
    import tomllib
except ImportError:
    print("python 3.11 or newer required (tomllib is missing)")
    sys.exit(2)
import xml.etree.ElementTree as ET

ID_RE = re.compile(r"^[a-z0-9-]+/[a-z0-9-]+$")
CAP_RE = re.compile(r"^[a-z0-9-]+$")
# A token is <capability>/<slug>#<key>; the characters on both sides must not be
# ASCII letters, digits, _, -, / or #, so lookalikes never match as a whole.
# The key may not end in a hyphen, so `a/b#kk-` is not a token for `a/b#k`.
TOKEN_RE = re.compile(
    r"(?<![A-Za-z0-9_\-/#])([a-z0-9-]+/[a-z0-9-]+)#([a-z0-9-]*[a-z0-9])(?![A-Za-z0-9_\-/#])"
)
# A near-token has a key ending in hyphens (`a/b#kk-`); it is reported, never silently ignored.
NEAR_TOKEN_RE = re.compile(
    r"(?<![A-Za-z0-9_\-/#])([a-z0-9-]+/[a-z0-9-]+#[a-z0-9-]*-)(?![A-Za-z0-9_\-/#])"
)
REQ_RE = re.compile(r"^###\s+Requirement:\s*(.+?)\s*$")
SECTION_RE = re.compile(r"^##\s+(ADDED|MODIFIED|REMOVED|RENAMED)\s+Requirements\s*$")
SCEN_RE = re.compile(r"^####\s+Scenario:\s*(.*?)\s*$")
FROM_RE = re.compile(r"^\s*-\s*FROM:\s*`?###\s*Requirement:\s*(.+?)\s*`?\s*$")
TO_RE = re.compile(r"^\s*-\s*TO:\s*`?###\s*Requirement:\s*(.+?)\s*`?\s*$")
NOT_RUN = {"notrun", "not_run", "not-run", "skipped", "suppressed", "disabled", "ignored", "pending"}
PASS_ATTR = {"run", "ran", "executed", "pass", "passed", "success", "succeeded", "ok", "completed"}
FAIL_ATTR = {"fail", "failed", "failure"}
ERROR_ATTR = {"error", "errored", "broken"}
LAYER_RE = re.compile(r"^##\s+:(\S+)")
SCEN_LINE_RE = re.compile(r"^\s*Scenarios:\s*(.*)$")
ID_LINE_RE = re.compile(r"^\s*ID:\s*(\S+)\s*$")


class Refusal(Exception):
    def __init__(self, problems):
        super().__init__("; ".join(problems))
        self.problems = problems


def read(path):
    with open(path, encoding="utf-8", errors="replace") as f:
        return f.read()


def split_blocks(lines):
    """(preamble lines, [(name, block lines, lead lines)], tail lines) for a spec body.

    A `## ` heading ends the current requirement; the lines from it up to the next
    `### Requirement:` are that block's lead (the tail after the last block), so a requirement
    after an intervening section still owns its own body."""
    pre, blocks, gap = [], [], []
    cur = None
    for line in lines:
        m = REQ_RE.match(line)
        if m:
            cur = (m.group(1), [line], gap)
            blocks.append(cur)
            gap = []
        elif line.startswith("## ") and cur is not None:
            cur = None
            gap.append(line)
        elif cur is not None:
            cur[1].append(line)
        elif blocks:
            gap.append(line)
        else:
            pre.append(line)
    return pre, blocks, gap


def scenarios(block_lines):
    """[(id or None, title)] for the scenario headings in a block."""
    out = []
    for i, line in enumerate(block_lines):
        m = SCEN_RE.match(line)
        if not m:
            continue
        title = m.group(1)
        pm = re.match(r"^\[([^\]]*)\]\s*(.*)$", title)
        sid = None
        if pm:
            sid, title = pm.group(1).strip(), pm.group(2)
        else:
            for nxt in block_lines[i + 1:]:
                if not nxt.strip():
                    continue
                im = ID_LINE_RE.match(nxt)
                if im:
                    sid = im.group(1)
                break
        out.append((sid, title))
    return out


def parse_delta(text):
    ops = {"ADDED": [], "MODIFIED": [], "REMOVED": [], "RENAMED": [], "PURPOSE": None, "PROBLEMS": []}
    section, cur, pending_from = None, None, None
    purpose = None

    def close_rename():
        if pending_from is not None:
            ops["PROBLEMS"].append(f"RENAMED FROM without a TO: {pending_from}")

    for line in text.splitlines():
        sm = SECTION_RE.match(line)
        if sm:
            close_rename()
            section, cur, pending_from = sm.group(1), None, None
            continue
        if line.startswith("## "):
            close_rename()
            section, cur, pending_from = None, None, None
            purpose = [] if re.match(r"^##\s+Purpose\s*$", line) else None
            if purpose is not None:
                ops["PURPOSE"] = purpose
            else:
                ops["PROBLEMS"].append(f"unrecognised level-two heading: {line.strip()}")
            continue
        if section is None and REQ_RE.match(line):
            ops["PROBLEMS"].append(f"requirement outside a recognised section: {line.strip()}")
            continue
        if purpose is not None and section is None:
            purpose.append(line)
            continue
        if section == "RENAMED":
            fm, tm = FROM_RE.match(line), TO_RE.match(line)
            if fm:
                close_rename()
                pending_from = fm.group(1)
            elif tm:
                if pending_from is None:
                    ops["PROBLEMS"].append(f"RENAMED TO without a FROM: {tm.group(1)}")
                else:
                    ops["RENAMED"].append((pending_from, tm.group(1)))
                    pending_from = None
            elif line.strip():
                ops["PROBLEMS"].append(f"RENAMED section line not recognised: {line.strip()}")
            continue
        if section is None:
            continue
        rm = REQ_RE.match(line)
        if rm:
            cur = (rm.group(1), [line])
            ops[section].append(cur)
        elif cur is not None:
            cur[1].append(line)
        elif SCEN_RE.match(line):
            ops["PROBLEMS"].append(f"scenario before any requirement in {section} Requirements: {line.strip()}")
    close_rename()
    if ops["PURPOSE"] is not None:
        body = "\n".join(ops["PURPOSE"]).strip()
        ops["PURPOSE"] = body or None
    return ops


def list_caps(root):
    caps = {}
    if os.path.isdir(root):
        for name in sorted(os.listdir(root)):
            p = os.path.join(root, name, "spec.md")
            if os.path.isfile(p):
                caps[name] = p
    return caps


def new_preamble(cap, purpose=None):
    if not purpose:
        purpose = (f"Defines the {cap} capability: the behaviour its requirements "
                   "state and its scenarios verify.")
    return [f"# {cap} Specification", "", "## Purpose", *purpose.splitlines(), "", "## Requirements", ""]


def render(pre, blocks, tail):
    parts = ["\n".join(pre).rstrip() + "\n\n"]
    for _, lines, lead in blocks:
        if lead:
            parts.append("\n".join(lead).rstrip() + "\n\n")
        parts.append("\n".join(lines).rstrip() + "\n\n")
    text = "".join(parts)
    if tail:
        text += "\n".join(tail).rstrip() + "\n"
    return text.rstrip() + "\n"


def apply_cap(cap, living_text, ops):
    problems = [f"{cap}: {p}" for p in ops.get("PROBLEMS", [])]
    if living_text is None:
        pre, blocks, tail = new_preamble(cap, ops.get("PURPOSE")), [], []
    else:
        pre, blocks, tail = split_blocks(living_text.splitlines())
    blocks = [(n, list(ls), list(ld)) for n, ls, ld in blocks]
    original = {b[0] for b in blocks}
    targets = [n for n, _ in ops["MODIFIED"]] + [n for n, _ in ops["REMOVED"]] + [o for o, _ in ops["RENAMED"]]
    repeated = sorted({n for n in targets if targets.count(n) > 1})
    if repeated:
        problems.extend(f"{cap}: requirement targeted more than once in one delta: {n}" for n in repeated)
        return None, problems
    added = [n for n, _ in ops["ADDED"]]
    new_names = [n for _, n in ops["RENAMED"]]
    for kind in ("MODIFIED", "REMOVED"):
        for n, _ in ops[kind]:
            if n not in original:
                problems.append(f"{cap}: {kind} requirement not found in the living spec before this delta: {n}")
    for old, new in ops["RENAMED"]:
        if old not in original:
            problems.append(f"{cap}: RENAMED requirement not found in the living spec before this delta: {old}")
        if new in original:
            problems.append(f"{cap}: RENAMED to a name that already exists in the living spec: {new}")
        if new in added:
            problems.append(f"{cap}: RENAMED to a name that is also ADDED: {new}")
        if new in [n for kind in ("MODIFIED", "REMOVED") for n, _ in ops[kind]] or new in [o for o, _ in ops["RENAMED"]]:
            problems.append(f"{cap}: RENAMED to a name that is also the target of another operation: {new}")
        if new_names.count(new) > 1:
            problems.append(f"{cap}: requirement is the RENAMED target more than once: {new}")
    if len(problems) > len(ops.get("PROBLEMS", [])):
        return None, sorted(set(problems), key=problems.index)

    def find(name):
        for i, b in enumerate(blocks):
            if b[0] == name:
                return i
        return None

    for old, new in ops["RENAMED"]:
        i = find(old)
        if i is None:
            problems.append(f"{cap}: RENAMED requirement not found: {old}")
            continue
        ls = blocks[i][1]
        ls[0] = f"### Requirement: {new}"
        blocks[i] = (new, ls, blocks[i][2])
    for name, _ in ops["REMOVED"]:
        i = find(name)
        if i is None:
            problems.append(f"{cap}: REMOVED requirement not found: {name}")
        else:
            lead = blocks[i][2]
            del blocks[i]
            if lead:  # the intervening section stays where it was: ahead of the next block, else the tail
                if i < len(blocks):
                    blocks[i] = (blocks[i][0], blocks[i][1], lead + blocks[i][2])
                else:
                    tail = lead + tail
    for name, ls in ops["MODIFIED"]:
        i = find(name)
        if i is None:
            problems.append(f"{cap}: MODIFIED requirement not found: {name}")
        else:
            blocks[i] = (name, list(ls), blocks[i][2])
    for name, ls in ops["ADDED"]:
        blocks.append((name, list(ls), []))

    seen = set()
    for name, _, _ in blocks:
        if name in seen:
            problems.append(f"{cap}: duplicate requirement name: {name}")
        seen.add(name)
    ids = {}
    for name, ls, _ in blocks:
        for sid, title in scenarios(ls):
            if sid is None or not ID_RE.match(sid):
                problems.append(f"{cap}: scenario without a valid ID in requirement {name}: {title or sid}")
                continue
            if sid in ids:
                problems.append(f"{sid}: duplicate scenario ID in {cap}")
            ids[sid] = name
            if sid.split("/")[0] != cap:
                problems.append(f"{sid}: scenario ID prefix does not match capability {cap}")
    if not blocks:
        return "", problems  # the delta emptied the capability: callers delete it
    return render(pre, blocks, tail), problems


def path_problem(path, label):
    """Message when `path` is not relative to the working directory or has a symlinked component
    (each component at or below the working directory is checked, the last included), else None."""
    parts = [c for c in path.split("/") if c not in ("", ".")]
    if os.path.isabs(path) or ".." in parts:
        return f"{path}: {label} must be a relative path that stays inside the working directory"
    cur = ""
    for c in parts:
        cur = os.path.join(cur, c)
        if os.path.islink(cur):
            return f"{cur}: {label} has a symlinked path component ({path}); refusing to read or write through it"
    return None


def symlink_problems(root, label="spec tree"):
    """Messages for a symlinked root, capability directory or spec.md under it."""
    if os.path.islink(root):
        return [f"{root}: {label} is a symlink; refusing to read or write through it"]
    out = []
    if os.path.isdir(root):
        for name in sorted(os.listdir(root)):
            d = os.path.join(root, name)
            if os.path.islink(d):
                out.append(f"{d}: capability directory is a symlink; refusing to read or write through it")
            elif os.path.isdir(d) and os.path.islink(os.path.join(d, "spec.md")):
                out.append(f"{os.path.join(d, 'spec.md')}: spec.md is a symlink; refusing to read or write through it")
    return out


def project_relative(path):
    """`path` relative to the working directory when it resolves at or below it, else None."""
    cwd = os.getcwd()
    rel = path
    if os.path.isabs(path):
        for base in (cwd, os.path.realpath(cwd)):
            cand = os.path.relpath(path, base)
            if cand != ".." and not cand.startswith(".." + os.sep):
                rel = cand
                break
        else:
            return None
    if ".." in rel.split(os.sep):
        real = os.path.realpath(cwd)
        if os.path.commonpath([real, os.path.realpath(os.path.join(cwd, rel))]) != real:
            return None
    return rel


def build_effective(living_dir, changes):
    """({capability: text} for the whole effective tree, touched), or raise Refusal.

    Changes apply in order, each against the result of the one before."""
    problems = []
    for label, p in [("--living", living_dir)] + [("--change", c) for c in changes]:
        msg = path_problem(p, label)
        if msg:
            problems.append(msg)
    if problems:
        raise Refusal(problems)
    problems = symlink_problems(living_dir)
    for change in changes:
        problems.extend(symlink_problems(os.path.join(change, "specs"), "change specs directory"))
    if problems:
        raise Refusal(problems)
    caps = {c: read(p) for c, p in list_caps(living_dir).items()}
    touched = set()
    for change in changes:
        for cap, path in list_caps(os.path.join(change, "specs")).items():
            if not CAP_RE.match(cap):
                problems.append(f"{cap}: capability name must match [a-z0-9-]+")
                continue
            text, probs = apply_cap(cap, caps.get(cap) or None, parse_delta(read(path)))
            problems.extend(f"{change}: {p}" for p in probs)
            if text is None:
                continue
            caps[cap] = text
            touched.add(cap)
    if problems:
        raise Refusal(problems)
    return caps, sorted(touched)


def hardlink_problems(root, caps):
    """Messages for each spec.md to be written whose link count is above 1 (writing it would
    change the other names for the same file)."""
    out = []
    for cap, text in caps.items():
        p = os.path.join(root, cap, "spec.md")
        if text and os.path.isfile(p) and not os.path.islink(p) and os.stat(p).st_nlink > 1:
            out.append(f"{p}: spec.md has more than one hard link; refusing to write it")
    return out


def atomic_write(path, text):
    """Write `text` to a new file beside `path` and rename it over `path`, never truncating in place."""
    d = os.path.dirname(path)
    if os.path.exists(path):
        mode = os.stat(path).st_mode & 0o777
    else:
        um = os.umask(0)
        os.umask(um)
        mode = 0o666 & ~um
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".spec-", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        if os.path.lexists(tmp):
            os.remove(tmp)
        raise


def write_tree(root, caps):
    for cap, text in caps.items():
        d = os.path.join(root, cap)
        os.makedirs(d, exist_ok=True)
        atomic_write(os.path.join(d, "spec.md"), text)


def remove_caps(root, names):
    """Delete each named capability's spec.md (and its directory when then empty); the names removed."""
    gone = []
    for cap in names:
        p = os.path.join(root, cap, "spec.md")
        if os.path.lexists(p):
            os.remove(p)
            gone.append(cap)
            try:
                os.rmdir(os.path.join(root, cap))
            except OSError:
                pass
    return gone


def destination_problems(root, names):
    """Messages for each capability under `root` whose path exists but is not a real directory
    holding (at most) a regular-file spec.md."""
    out = []
    for cap in names:
        d = os.path.join(root, cap)
        sp = os.path.join(d, "spec.md")
        if os.path.lexists(d) and (os.path.islink(d) or not os.path.isdir(d)):
            out.append(f"{d}: capability path exists and is not a directory; refusing")
        elif os.path.lexists(sp) and (os.path.islink(sp) or not os.path.isfile(sp)):
            out.append(f"{sp}: spec.md exists and is not a regular file; refusing")
    return out


def cmd_effective(args):
    try:
        caps, _ = build_effective(args.living, args.change or [])
        caps = {c: t for c, t in caps.items() if t}
    except Refusal as r:
        print("refused: nothing written", file=sys.stderr)
        for p in r.problems:
            print(p)
        return 1
    if args.out:
        bad = []
        rel = project_relative(args.out)
        if rel is not None:
            msg = path_problem(rel, "--out")
            if msg:
                bad.append(msg)
        bad.extend(symlink_problems(args.out, "--out directory"))
        if os.path.lexists(args.out) and not (
            os.path.isdir(args.out) and not os.listdir(args.out)
        ):
            bad.append(f"{args.out}: --out must be a new or empty directory; refusing")
        for cap in caps:
            d = os.path.join(args.out, cap)
            if os.path.islink(d) or os.path.islink(os.path.join(d, "spec.md")):
                bad.append(f"{d}: would be written through a symlink; refusing")
        bad.extend(hardlink_problems(args.out, caps))
        bad.extend(destination_problems(args.living, [c for c in caps if os.path.lexists(os.path.join(args.living, c))]))
        if bad:
            print("refused: nothing written", file=sys.stderr)
            for p in bad:
                print(p)
            return 1
        os.makedirs(args.out, exist_ok=True)
        write_tree(args.out, caps)
        print(f"wrote {len(caps)} capabilities to {args.out}")
    else:
        for cap in sorted(caps):
            print(f"=== {cap}/spec.md ===")
            print(caps[cap], end="")
    return 0


def cmd_merge(args):
    try:
        caps, touched = build_effective(args.living, [args.change])
    except Refusal as r:
        print("refused: nothing written", file=sys.stderr)
        for p in r.problems:
            print(p)
        return 1
    if not touched:
        print("no capability deltas in the change; living spec unchanged")
        return 0
    writes = {c: caps[c] for c in touched if caps[c]}
    bad = destination_problems(args.living, touched)
    bad.extend(hardlink_problems(args.living, writes))
    if bad:
        print("refused: nothing written", file=sys.stderr)
        for p in bad:
            print(p)
        return 1
    write_tree(args.living, writes)
    gone = remove_caps(args.living, [c for c in touched if not caps[c]])
    if writes:
        print("merged: " + ", ".join(writes))
    for cap in gone:
        print(f"removed: {cap}")
    return 0


GLOB_CHARS = re.compile(r"[*?\[]")


def link_component(path):
    """First symlinked component of relative `path` (the link's own path), else None."""
    cur = ""
    for c in [c for c in path.split("/") if c not in ("", ".")]:
        cur = os.path.join(cur, c)
        if os.path.islink(cur):
            return cur
    return None


def link_message(p, what="test source"):
    return f"{p}: {what} is a symlink or lies under one; refusing to read or traverse it"


def expand(patterns, what="test source"):
    """(files, problems): source files matched by `patterns`, walked with scandir without following
    symlinks. A symlink met anywhere (literal prefix, matched entry, or any entry below a `**`) is a
    problem naming the link itself; nothing beneath it is listed or read. A directory that cannot be
    listed (permission denied, I/O error) is a problem naming it, so it never reads as no match."""
    files, problems = [], []

    def refuse(p):
        msg = link_message(p, what)
        if msg not in problems:
            problems.append(msg)

    def walk(d, comps, deep):
        if not comps:
            return
        try:
            entries = sorted(os.scandir(d or "."), key=lambda e: e.name)
        except (FileNotFoundError, NotADirectoryError):
            return
        except OSError as e:
            msg = f"{d or '.'}: cannot scan source directory ({e.strerror or type(e).__name__})"
            if msg not in problems:
                problems.append(msg)
            return
        comp, rest = comps[0], comps[1:]
        if comp == "**":
            if rest:
                walk(d, rest, deep)
            for e in entries:
                if e.name.startswith("."):
                    continue
                p = os.path.join(d, e.name)
                if e.is_symlink():
                    refuse(p)
                elif e.is_dir(follow_symlinks=False):
                    walk(p, comps, True)
            return
        for e in entries:
            if e.name.startswith(".") and not comp.startswith("."):
                continue
            p = os.path.join(d, e.name)
            if e.is_symlink():
                if fnmatch.fnmatchcase(e.name, comp) or deep:
                    refuse(p)
                continue
            if not fnmatch.fnmatchcase(e.name, comp):
                continue
            if rest:
                if e.is_dir(follow_symlinks=False):
                    walk(p, rest, False)
            elif e.is_file(follow_symlinks=False) and p not in files:
                files.append(p)

    for pat in patterns:
        comps = [c for c in pat.split("/") if c not in ("", ".")]
        if not comps:
            continue
        i = 0
        while i < len(comps) and not GLOB_CHARS.search(comps[i]):
            i += 1
        prefix = "/".join(comps[:i])
        link = link_component(prefix) if prefix else None
        if i == len(comps):
            link = link_component(prefix)
            if link:
                refuse(link)
            elif os.path.isfile(prefix) and prefix not in files:
                files.append(prefix)
            continue
        if link:
            refuse(link)
            continue
        rest = comps[i:]
        if rest[-1] == "**":
            rest.append("*")
        walk(prefix, rest, False)
    return files, problems


def load_config(path):
    """(config dict, None) or (None, error message)."""
    if not path:
        return {}, None
    rel = project_relative(path)
    if rel is not None:
        msg = path_problem(rel, "--config")
        if msg:
            return None, msg
    if not os.path.isfile(path):
        return None, f"config file missing: {path}"
    try:
        with open(path, "rb") as f:
            return tomllib.load(f), None
    except (OSError, tomllib.TOMLDecodeError) as e:
        return None, f"config file unreadable: {path}: {e}"


def config_problem(cfg, path):
    """Message naming the first config key whose value has the wrong type, else None."""
    def strings(v):
        return isinstance(v, str) or (isinstance(v, list) and all(isinstance(i, str) for i in v))
    if "test_command" in cfg and not isinstance(cfg["test_command"], str):
        return f"config `test_command` must be a string: {path}"
    for key in ("reports", "sources"):
        if key in cfg and not strings(cfg[key]):
            return f"config `{key}` must be an array of strings: {path}"
    pending = cfg.get("pending", {})
    if not isinstance(pending, dict):
        return ("config `pending` must be a table of <change> = [scenario IDs], "
                f"not a flat value: {path}")
    for key, ids in pending.items():
        if not isinstance(ids, list) or not all(isinstance(i, str) for i in ids):
            return f"config pending.{key} must be an array of scenario IDs: {path}"
    return None


def as_list(v):
    return [v] if isinstance(v, str) else v


def report_path_problem(r):
    """Message when a report path could not be a JUnit report file, else None: it must end in
    `.xml`, have no hidden component and not lie under `openspec/`."""
    parts = [c for c in re.split(r"[\\/]+", r) if c not in ("", ".")]
    if not r.endswith(".xml"):
        return f"report path must end in .xml: {r}"
    if any(c.startswith(".") and c != ".." for c in parts):
        return f"report path has a hidden component: {r}"
    if parts and parts[0] == "openspec":
        return f"report path lies under openspec/: {r}"
    return None


def local(tag):
    """Element name without its XML namespace."""
    return tag.rsplit("}", 1)[-1] if isinstance(tag, str) else ""


def validate_paths(entries, reports, forbid_dir=False):
    """Error message for the first unsafe entry, or None.

    Entries must be relative with no `..`; each report must resolve (symlinks
    included) inside the working directory, and with forbid_dir not be a directory."""
    for entry in entries:
        parts = re.split(r"[\\/]+", entry)
        if os.path.isabs(entry) or ".." in parts:
            return f"path must be relative and stay inside the working directory: {entry}"
    cwd = os.path.realpath(os.getcwd())
    for r in reports:
        msg = report_path_problem(r)
        if msg:
            return msg
        rel = project_relative(r)
        link = link_component(rel) if rel is not None else None
        if link:
            return link_message(link, "report path")
        if os.path.commonpath([cwd, os.path.realpath(r)]) != cwd:
            return f"report resolves outside the working directory: {r}"
        if forbid_dir and os.path.isdir(r):
            return f"report path is a directory: {r}"
    return None


def report_hardlink_problems(reports):
    """Messages for each report file whose link count is above 1: its bytes are also another file's
    (a fixture's, say), so it is no evidence that this run wrote it. For `check` only: `clean`
    removes just the report's own name."""
    return [f"{r}: report has more than one hard link; refusing to read it"
            for r in reports if os.path.isfile(r) and os.stat(r).st_nlink > 1]


def resolve_reports(reports):
    """(targets, empty patterns, problems): plain entries stay as written, a glob entry is replaced by
    the files it matches (walked without following symlinks, each held to the report path rules)."""
    targets, empty, problems = [], [], []
    for r in reports:
        if not GLOB_CHARS.search(r):
            matched = [r]
        else:
            matched, probs = expand([r], "report path")
            problems.extend(m for m in probs if m not in problems)
            for m in matched:
                msg = report_path_problem(m)
                if msg:
                    problems.append(msg)
            if not matched and not probs:
                empty.append(r)
        targets.extend(m for m in matched if m not in targets)
    return targets, empty, problems


def cmd_clean(args):
    cfg, err = load_config(args.config)
    err = err or config_problem(cfg, args.config)
    if err:
        print(f"refused: {err}")
        return 2
    reports = as_list(args.reports if args.reports else cfg.get("reports", []))
    if not reports:
        print("refused: no reports declared (config key `reports` or --reports)")
        return 2
    err = validate_paths(reports, reports, forbid_dir=True)
    if not err:
        for r in reports:
            if GLOB_CHARS.search(r):
                continue
            err = path_problem(os.path.dirname(r), "report parent directory")
            if err:
                break
    if err:
        print(f"refused: nothing deleted: {err}")
        return 2
    reports, _, rprobs = resolve_reports(reports)
    if rprobs:
        for m in rprobs:
            print(f"refused: nothing deleted: {m}")
        return 2
    for r in reports:
        if os.path.lexists(r):
            try:
                root_tag = local(ET.parse(r).getroot().tag)
            except (ET.ParseError, OSError) as e:
                print(f"refused: nothing deleted: {r}: not a readable XML report: {e}")
                return 2
            if root_tag not in ("testsuites", "testsuite"):
                print(f"refused: nothing deleted: {r}: not a JUnit report (root element <{root_tag}>)")
                return 2
    source_globs = as_list(cfg.get("sources", []))
    if source_globs:
        err = validate_paths(source_globs, [])
        if err:
            print(f"refused: nothing deleted: {err}")
            return 2
        files, link_problems = expand(source_globs)
        if link_problems:
            for m in link_problems:
                print(f"refused: nothing deleted: {m}")
            return 2
        real_sources = {os.path.realpath(f) for f in files}
        overlap = [r for r in reports if os.path.realpath(r) in real_sources]
        if overlap:
            for r in overlap:
                print(f"refused: nothing deleted: {r}: source also listed as a report")
            return 2
    removed = []
    for r in reports:
        if os.path.lexists(r):
            os.remove(r)
            removed.append(r)
    for r in removed:
        print(f"removed: {r}")
    if not removed:
        print("nothing to remove")
    return 0


def read_layers(tasks_path):
    """([(layer, set of scenario IDs)] in order, malformed entries) from a change's tasks.md."""
    layers, malformed = [], []
    for line in read(tasks_path).splitlines():
        lm = LAYER_RE.match(line)
        if lm:
            layers.append((lm.group(1), set()))
            continue
        sm = SCEN_LINE_RE.match(line)
        if sm and layers:
            for entry in re.split(r"[,\s]+", sm.group(1)):
                entry = entry.strip("`")
                if not entry:
                    continue
                if ID_RE.match(entry):
                    layers[-1][1].add(entry)
                else:
                    malformed.append(entry)
    return layers, malformed


def evaluated_layers(contract_path):
    """Layers whose `## :<layer>` section in sprint-contract.md has an `Evaluated at:` line."""
    done, cur = set(), None
    if not os.path.isfile(contract_path):
        return done
    for line in read(contract_path).splitlines():
        lm = LAYER_RE.match(line)
        if lm:
            cur = lm.group(1)
        elif line.startswith("## "):
            cur = None
        elif cur is not None and re.match(r"^\s*Evaluated at:", line):
            done.add(cur)
    return done


def find_tasks(key):
    """(tasks.md path or None, refusal message or None) for a pending change name."""
    for base in (os.path.join("openspec", "changes", key), os.path.join("openspec", "changes", "archive", key)):
        msg = path_problem(base, "change directory")
        if msg:
            return None, msg
        p = os.path.join(base, "tasks.md")
        if os.path.lexists(p):
            msg = path_problem(p, "tasks.md")
            if msg:
                return None, msg
        if os.path.isfile(p):
            return p, None
    return None, None


def cmd_check(args):
    if not os.path.isabs(args.spec):
        msg = path_problem(args.spec, "--spec")
        if msg:
            print(f"no evidence: {msg}")
            return 2
    if not os.path.isdir(args.spec):
        print(f"no evidence: spec directory missing: {args.spec}")
        return 2
    rel_spec = project_relative(args.spec)
    if rel_spec is not None:
        link_msgs = []
        msg = path_problem(rel_spec, "--spec")
        if msg:
            link_msgs.append(msg)
        link_msgs.extend(symlink_problems(args.spec, "--spec directory"))
        if link_msgs:
            for m in link_msgs:
                print(f"no evidence: {m}")
            return 2
    cfg, err = load_config(args.config)
    err = err or config_problem(cfg, args.config)
    if err:
        print(f"no evidence: {err}")
        return 2
    source_globs = as_list(args.sources if args.sources else cfg.get("sources", []))
    reports = as_list(args.reports if args.reports else cfg.get("reports", []))
    pending_cfg = cfg.get("pending", {})
    for key in pending_cfg:
        if not re.match(r"^[a-z0-9][a-z0-9-]*$", key):
            print(f"no evidence: malformed pending key (a change name, [a-z0-9-]): {key}")
            return 2
    err = validate_paths([*source_globs, *reports], reports)
    if err:
        print(f"no evidence: {err}")
        return 2
    if not reports:
        print("no evidence: no reports declared (config key `reports` or --reports)")
        return 2
    if not source_globs:
        print("no evidence: no test sources declared (config key `sources` or --sources)")
        return 2

    files, link_problems = expand(source_globs)
    if link_problems:
        for m in link_problems:
            print(f"no evidence: {m}")
        return 2
    reports, empty_patterns, rprobs = resolve_reports(reports)
    rprobs.extend(report_hardlink_problems(reports))
    if rprobs:
        for m in rprobs:
            print(f"no evidence: {m}")
        return 2
    real_reports = {os.path.realpath(r) for r in reports}
    overlap = [f for f in files if os.path.realpath(f) in real_reports]
    if overlap:
        for f in overlap:
            print(f"no evidence: {f}: source also listed as a report")
        return 2

    problems = []

    # Reports first: with none fresh there is no evidence at all.
    fresh, roots = [], {}
    bad_paths = [f"{e}: report pattern matched no files" for e in empty_patterns]
    for r in reports:
        if not os.path.isfile(r):
            bad_paths.append(f"{r}: report missing")
        elif args.not_before is not None and os.path.getmtime(r) < args.not_before:
            bad_paths.append(f"{r}: report older than this run (stale)")
        else:
            try:
                root = ET.parse(r).getroot()
            except (ET.ParseError, OSError):
                root = None
            if root is None or local(root.tag) not in ("testsuites", "testsuite"):
                bad_paths.append(f"{r}: not a JUnit report (root element must be testsuites or testsuite)")
            else:
                roots[r] = root
                fresh.append(r)
    if not fresh:
        for b in bad_paths:
            print(b)
        print("no evidence: none of the listed reports exists fresh")
        return 2
    problems.extend(bad_paths)

    # Spec scenarios.
    spec_ids = {}
    n_scen = 0
    for cap, path in list_caps(args.spec).items():
        _, blocks, _ = split_blocks(read(path).splitlines())
        for name, ls, _ in blocks:
            for sid, title in scenarios(ls):
                n_scen += 1
                if sid is None or not ID_RE.match(sid):
                    problems.append(f"{cap}: scenario without a valid ID in requirement {name}: {title or sid}")
                elif sid in spec_ids:
                    problems.append(f"{sid}: duplicate scenario ID in the spec")
                else:
                    spec_ids[sid] = name

    # Source tokens.
    src_count = {}
    for path in files:
        for m in TOKEN_RE.finditer(read(path)):
            tok = f"{m.group(1)}#{m.group(2)}"
            src_count[tok] = src_count.get(tok, 0) + 1
    near = set()
    for path in files:
        near.update(m.group(1) for m in NEAR_TOKEN_RE.finditer(read(path)))
    for tok in sorted(near):
        problems.append(f"{tok}: malformed test token (a key may not end in a hyphen)")
    for tok, n in sorted(src_count.items()):
        if n > 1:
            problems.append(f"{tok}: token appears {n} times in test sources (each token names one test)")
    scen_with_token = set()
    for tok in sorted(src_count):
        sid = tok.split("#")[0]
        if sid in spec_ids:
            scen_with_token.add(sid)
        else:
            problems.append(f"{tok}: token names unknown scenario {sid}")
    pending_set = set()
    for key in sorted(pending_cfg):
        tasks, msg = find_tasks(key)
        if msg:
            problems.append(msg)
            continue
        if tasks is None:
            problems.append(f"{key}: pending change not found: {key}")
            continue
        layers, malformed = read_layers(tasks)
        if malformed:
            for entry in malformed:
                problems.append(f"{key}: malformed Scenarios entry {entry} in change {key}")
            continue
        later_layers = layers[1:]
        later = set().union(*(ids for _, ids in later_layers))
        contract = os.path.join(os.path.dirname(tasks), "sprint-contract.md")
        msg = path_problem(contract, "sprint-contract.md")
        if msg:
            problems.append(msg)
            continue
        evaluated = evaluated_layers(contract)
        for sid in sorted(set(pending_cfg[key])):
            if sid not in spec_ids:
                problems.append(f"{sid}: pending scenario not in spec")
            elif sid not in later:
                problems.append(f"{sid}: pending scenario not assigned to a later layer of {key}")
            else:
                layer = next(name for name, ids in later_layers if sid in ids)
                if layer in evaluated:
                    problems.append(f"{sid}: pending scenario's layer :{layer} of {key} already evaluated")
                else:
                    pending_set.add(sid)
    for sid in sorted(spec_ids):
        if sid not in scen_with_token and sid not in pending_set:
            problems.append(f"{sid}: no test token in sources")

    # Report results per token: list of "pass" / "skipped" / "failed" / "errored".
    results = {}
    for r in fresh:
        root = roots[r]
        suites, stack = [], [root]
        while stack:
            el = stack.pop()
            if local(el.tag) in ("testsuites", "testsuite"):
                for k in el:
                    if local(k.tag) == "testsuite":
                        stack.append(k)
                if local(el.tag) == "testsuite":
                    suites.append(el)
        for tc in (k for suite in suites for k in suite if local(k.tag) == "testcase"):
            bad = set()
            kids = {local(k.tag) for k in tc}
            if "error" in kids:
                bad.add("errored")
            if "failure" in kids:
                bad.add("failed")
            if "skipped" in kids:
                bad.add("skipped")
            for aname, raw in tc.attrib.items():
                name = local(aname)
                if name not in ("status", "result"):
                    continue
                val = raw.strip()
                low = val.lower()
                if low in PASS_ATTR:
                    continue
                if low in NOT_RUN:
                    bad.add("skipped")
                elif low in FAIL_ATTR:
                    bad.add("failed")
                elif low in ERROR_ATTR:
                    bad.add("errored")
                else:
                    bad.add(f"not passing ({name}={val})")
            status = sorted(bad) if bad else ["pass"]
            names = [v for a, v in tc.attrib.items() if local(a) == "name"]
            for nm in names:
                for m in NEAR_TOKEN_RE.finditer(nm):
                    problems.append(f"{m.group(1)}: malformed test token in a report testcase (a key may not end in a hyphen)")
                for m in TOKEN_RE.finditer(nm):
                    results.setdefault(f"{m.group(1)}#{m.group(2)}", []).extend(status)
    # Report-only tokens are validated too, but never credit a scenario.
    for tok in sorted(results):
        if tok in src_count:
            continue
        sid = tok.split("#")[0]
        if sid not in spec_ids:
            problems.append(f"{tok}: report token names unknown scenario {sid}")
            continue
        badk = sorted({s for s in results[tok] if s != "pass"})
        if badk:
            problems.append(f"{tok}: matching testcase {'/'.join(badk)}")
    for tok in sorted(src_count):
        if tok.split("#")[0] not in spec_ids:
            continue
        got = results.get(tok)
        if not got:
            problems.append(f"{tok}: no matching testcase in the reports")
        else:
            badk = sorted({s for s in got if s != "pass"})
            if badk:
                problems.append(f"{tok}: matching testcase {'/'.join(badk)}")

    if problems:
        for p in problems:
            print(p)
        return 1
    npend = len(pending_set)
    pend = f" ({npend} pending)" if npend else ""
    print(f"ok: {len(spec_ids)} scenarios{pend}, {len(src_count)} tests, all passing")
    return 0


def main(argv=None):
    ap = argparse.ArgumentParser(prog="spec-coverage.py")
    sub = ap.add_subparsers(dest="cmd", required=True)
    for name in ("effective", "merge"):
        p = sub.add_parser(name)
        p.add_argument("--living", required=True)
        if name == "effective":
            p.add_argument("--change", nargs="*", action="extend", default=[])
            p.add_argument("--out")
        else:
            p.add_argument("--change", required=True)
    p = sub.add_parser("check")
    p.add_argument("--spec", required=True)
    p.add_argument("--config")
    p.add_argument("--sources", nargs="+")
    p.add_argument("--reports", nargs="+")
    p.add_argument("--not-before", type=float, dest="not_before")
    p = sub.add_parser("clean")
    p.add_argument("--config")
    p.add_argument("--reports", nargs="+")
    args = ap.parse_args(argv)
    return {"effective": cmd_effective, "merge": cmd_merge, "check": cmd_check, "clean": cmd_clean}[args.cmd](args)


if __name__ == "__main__":
    sys.exit(main())
