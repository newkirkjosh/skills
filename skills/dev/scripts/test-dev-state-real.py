#!/usr/bin/env python3
"""Routing regressions using offline real git refs, snapshots and worktrees."""
from concurrent.futures import ThreadPoolExecutor
import json
import os
from pathlib import Path
import re
import runpy
import shutil
import subprocess
import sys
import tempfile

HELPERS = runpy.run_path(str(Path(__file__).with_name("test-dev-state.py")))
SNAPSHOT = HELPERS["snapshot"]
CLASSIFY = "Phase 4 steps 4–5, then Phase 5"


class Fixture:
    def __init__(self, temp):
        self.temp = Path(temp)
        self.root = self.temp / "repo"
        self.bin = self.temp / "bin"
        self.bin.mkdir()
        self.real_git = shutil.which("git")
        self.env = dict(os.environ, GIT_CONFIG_GLOBAL=os.devnull,
                        GIT_CONFIG_NOSYSTEM="1", GIT_AUTHOR_NAME="Fixture",
                        GIT_COMMITTER_NAME="Fixture", GIT_AUTHOR_EMAIL="fixture@example.com",
                        GIT_COMMITTER_EMAIL="fixture@example.com", GIT_OPTIONAL_LOCKS="0")
        for name in subprocess.run([self.real_git, "rev-parse", "--local-env-vars"],
                                   capture_output=True, text=True).stdout.split():
            self.env.pop(name, None)  # A caller's repository variables must not redirect the fixture.
        self.git("init", "-q", "-b", "main", str(self.root), cwd=self.temp)
        self.write("README.md", "Fixture repository\n")
        self.commit("base")
        self.base = self.git("rev-parse", "HEAD")
        self.git("update-ref", "refs/remotes/origin/main", self.base)
        self.state = {"branch": "main", "prs": [], "issues": {"11": "OPEN"},
                      "worktrees": []}
        self.trees = []
        for tool in ("git", "gh", "wt"):
            launcher = self.bin / tool
            launcher.write_text("#!/usr/bin/env bash\nexec python3 -I '"
                                + str(Path(__file__).with_name("test-dev-state.py").resolve())
                                + "' --fake " + tool + ' "$@"\n')
            launcher.chmod(0o755)

    def git(self, *args, cwd=None):
        result = subprocess.run([self.real_git, *args], cwd=cwd or self.root,
                                env=self.env, text=True, capture_output=True)
        if result.returncode:
            raise AssertionError("fixture git failed: " + repr(args) + ": " + result.stderr)
        return result.stdout.strip()

    def write(self, name, body, root=None):
        path = (root or self.root) / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(body)

    def commit(self, message, root=None):
        self.git("add", ".", cwd=root)
        self.git("-c", "commit.gpgsign=false", "-c", "core.hooksPath=/dev/null",
                 "commit", "-q", "-m", message, cwd=root)
        return self.git("rev-parse", "HEAD", cwd=root)

    def branch(self, name):
        self.git("checkout", "-q", "-b", name)
        self.state["branch"] = name

    def tree(self, branch, root=None):
        root = root or self.root
        # Real git reports the worktrees; this only adds them to the snapshot.
        self.trees.append({"branch": branch, "path": str(root)})

    def contract(self, layer="catalog", checked=True):
        return ("\n## :" + layer + "\n- [" + ("x" if checked else " ") + "] Evidence\n"
                + "Evaluated at: " + self.base + "\nCross-review: fixture, 1 pass, converged\n")

    def folder(self, name="feat-example", prefix="openspec/changes/", playbook="change",
               layers=("catalog",), issues=None, contracts=None, root=None):
        directory = prefix + name + "/"
        brief = "# Legacy brief\n" if playbook is None else "Playbook: " + playbook + "\n"
        self.write(directory + "scope-brief.md", brief, root)
        self.write(directory + "proposal.md", "# Proposal\n", root)
        self.write(directory + "tasks.md", "# Tasks\n" + "".join(
            "\n## :" + layer + "\n- [ ] Implement\n" for layer in layers), root)
        self.write(directory + "issues.md", issues or "catalog: 11\n", root)
        self.write(directory + "sprint-contract.md", "# Contract\n" + (
            contracts if contracts is not None else self.contract()), root)

    def implementation(self, branch="feat/example", name="feat-example", **folder_args):
        self.branch(branch)
        self.folder(name, **folder_args)
        self.write("example.py", "fixture = True\n")
        self.head = self.commit("implementation")
        self.tree(branch)

    def pr(self, branch="feat/example", state="OPEN", number=23, **extra):
        value = {"number": number, "state": state, "isDraft": False,
                 "headRefName": branch, "headRefOid": self.git("rev-parse", branch),
                 "baseRefName": "main", "url": "https://github.com/owner/repo/pull/" + str(number),
                 "isCrossRepository": False, "headRepository": {"name": "repo", "nameWithOwner": "owner/repo"},
                 "headRepositoryOwner": {"login": "owner"}}
        value.update(extra)
        self.state["prs"].append(value)

    def inspect(self, script, args, step=None, playbook="change", error=None, cwd=None, absent=None):
        result = self.outcome(script, args, cwd)
        output = result.stdout + result.stderr
        if error:
            assert result.returncode != 0 and error in output.lower(), (
                "expected rejection containing " + repr(error) + "; got " + output.strip())
            assert "Step:" not in result.stdout, "fabricated step on rejected evidence"
            assert not absent or absent not in output.lower(), (
                "unexpected diagnostic " + repr(absent) + "; got " + output.strip())
        else:
            assert result.returncode == 0, "unexpected failure: " + output.strip()
            assert "Playbook: " + playbook in result.stdout.splitlines(), output.strip()
            assert "Step: " + step in result.stdout.splitlines(), output.strip()
        return result.stdout

    def outcome(self, script, args, cwd=None):
        # Runs the script read-only and returns the completed process unjudged.
        fixture = self.temp / "fixture.json"
        self.state["worktrees"] = self.trees
        fixture.write_text(json.dumps(self.state))
        violations = self.temp / "violations"
        env = dict(self.env, PATH=str(self.bin) + os.pathsep + self.env["PATH"],
                   DEV_STATE_REAL_GIT=self.real_git, DEV_STATE_FIXTURE=str(fixture),
                   DEV_STATE_CALLS=str(self.temp / "calls"), DEV_STATE_VIOLATIONS=str(violations))
        # Include actual refs, the index and every worktree in the read-only check.
        before = SNAPSHOT(self.root), [SNAPSHOT(Path(t["path"])) for t in self.trees]
        result = subprocess.run(["bash", str(script), *args], cwd=cwd or self.root,
                                env=env, text=True, capture_output=True, timeout=30)
        after = SNAPSHOT(self.root), [SNAPSHOT(Path(t["path"])) for t in self.trees]
        assert before == after, "repository, refs, index or worktree changed"
        assert not violations.exists(), "unsupported/mutating command: " + violations.read_text()
        return result


def main(script):
    tests = []

    def test(name):
        def decorate(function):
            tests.append((name, function))
            return function
        return decorate

    @test("R1: repository root and subdirectory select identical implementation evidence")
    def cwd_independent(f):
        f.implementation()
        nested = f.root / "nested"
        nested.mkdir()
        at_root = f.inspect(script, ["feat-example"], CLASSIFY)
        beneath_root = f.inspect(script, ["feat-example"], CLASSIFY, cwd=nested)
        assert at_root == beneath_root, "cwd changed public routing result"

    @test("R2: hyphenated branch does not borrow archived prefix folder")
    def prefix_folder(f):
        f.folder("feat-dev", prefix="openspec/changes/archive/")
        f.commit("archived unrelated change")
        f.branch("feat/dev-state")
        f.write("example.py", "fixture = True\n")
        f.commit("new implementation without artifacts")
        f.tree("feat/dev-state")
        f.inspect(script, ["feat/dev-state"], "Reconstruct change folder", "unresolved")

    @test("R2: fix branch does not borrow unrelated same-slug folder from default checkout")
    def unrelated_legacy_slug(f):
        f.branch("fix/onboarding")
        f.write("example.py", "fixture = True\n")
        f.commit("implementation without artifacts")
        f.git("checkout", "-q", "main")
        f.state["branch"] = "main"
        f.folder("feat-onboarding")
        f.inspect(script, ["fix/onboarding"], "Reconstruct change folder", "unresolved")

    @test("R3: merged sibling prefix PR does not close out this change")
    def merged_sibling(f):
        f.implementation(branch="feat/dev", name="feat-dev")
        sibling = f.temp / "sibling"
        f.git("worktree", "add", "-q", "-b", "feat/dev-state", str(sibling), "main")
        f.tree("feat/dev-state", sibling)
        f.pr("feat/dev-state", "MERGED")
        f.inspect(script, ["feat-dev"], CLASSIFY)

    @test("R4: shared unit with unchecked later section re-evaluates ready PR")
    def shared_unchecked(f):
        f.implementation(layers=("core", "ui"), issues="core: 11\nui: 11\n",
                         contracts=f.contract("core") + f.contract("ui", checked=False))
        f.pr()
        f.inspect(script, ["feat-example"], "Phase 5: Re-evaluation")

    @test("R4: missing section in shared unit starts whole-unit evaluation")
    def shared_missing(f):
        f.implementation(layers=("core", "ui"), issues="core: 11\nui: 11\n",
                         contracts=f.contract("core"))
        f.inspect(script, ["feat-example"], "Phase 3: Evaluation (start)")

    @test("R5: existing branch snapshot precedes stale default checkout artifacts")
    def branch_snapshot(f):
        f.implementation(playbook="bug-fix")
        f.trees = []
        f.git("checkout", "-q", "main")
        f.state["branch"] = "main"
        f.folder(playbook="change")
        f.inspect(script, ["feat/example"], CLASSIFY, "bug-fix")

    @test("R6: change-name re-evaluation validates first open layer branch head")
    def reevaluate_open_layer(f):
        f.implementation(layers=("core", "ui"), issues="core: 11\nui: 12\n",
                         contracts=f.contract("core"))
        f.state["issues"] = {"11": "CLOSED", "12": "OPEN"}
        ui_tree = f.temp / "ui-worktree"
        f.git("worktree", "add", "-q", "-b", "feat/example-ui", str(ui_tree), "feat/example")
        f.write("ui.py", "fixture = True\n", root=ui_tree)
        ui_head = f.commit("next layer implementation", ui_tree)
        f.tree("feat/example-ui", ui_tree)
        f.inspect(script, ["feat-example", "--reevaluate-head", ui_head],
                  "Phase 3: Evaluation (fresh evaluator)")

    @test("R7: foreign repository PR URL is rejected before routing")
    def foreign_url(f):
        f.implementation()
        f.pr(url="https://github.com/other/repository/pull/23")
        f.inspect(script, ["https://github.com/other/repository/pull/23"], error="repository")

    @test("R7: same-repository PR URL with cross-repository head is rejected")
    def foreign_head(f):
        f.implementation()
        f.pr(isCrossRepository=True, headRepository={"name": "repo", "nameWithOwner": "other/repo"},
             headRepositoryOwner={"login": "other"})
        f.inspect(script, ["https://github.com/owner/repo/pull/23"], error="repository")

    @test("E3: verified legacy fix worktree gives same fallback for branch and folder input")
    def legacy_identity(f):
        worktree = f.temp / "fix-worktree"
        f.git("worktree", "add", "-q", "-b", "fix/example", str(worktree), "main")
        f.folder(playbook=None, root=worktree)
        f.write("example.py", "fixture = True\n", root=worktree)
        f.commit("legacy fix implementation", worktree)
        f.tree("fix/example", worktree)
        branch_result = f.inspect(script, ["fix/example"], CLASSIFY, "bug-fix")
        folder_result = f.inspect(script, ["feat-example"], CLASSIFY, "bug-fix")
        assert branch_result == folder_result, "input spelling changed verified branch identity"

    def inherited_archive(f, branches):
        f.folder("feat-onboarding", prefix="openspec/changes/archive/", playbook=None)
        archived = f.commit("archive completed change on default branch")
        f.git("update-ref", "refs/remotes/origin/main", archived)
        f.state["issues"] = {"11": "CLOSED"}
        for branch in branches:
            f.git("checkout", "-q", "main")
            f.branch(branch)
            f.write(branch.partition("/")[0] + ".py", "fixture = True\n")
            f.commit("unrelated implementation inheriting archived artifacts")
        f.tree(branches[-1])

    @test("B1: branch cannot own an archived legacy folder inherited from main")
    def inherited_branch(f):
        inherited_archive(f, ["fix/onboarding"])
        f.inspect(script, ["fix/onboarding"], "Reconstruct change folder", "unresolved")

    @test("B1: archived legacy folder does not adopt unrelated inherited fix branch")
    def inherited_folder(f):
        inherited_archive(f, ["fix/onboarding"])
        f.inspect(script, ["feat-onboarding"], "Phase 6: Cleanup", "change")

    @test("B1: unrelated branches inheriting the same archive do not make folder ambiguous")
    def inherited_ambiguity(f):
        inherited_archive(f, ["fix/onboarding", "chore/onboarding"])
        f.inspect(script, ["feat-onboarding"], "Phase 6: Cleanup", "change")

    @test("B2: same-name fork PR is ignored during discovery but rejected as explicit target")
    def fork_discovery(f):
        f.implementation()
        f.pr()
        f.pr(state="CLOSED", number=24, isCrossRepository=True,
             headRepository={"name": "repo", "nameWithOwner": "other/repo"},
             headRepositoryOwner={"login": "other"})
        f.inspect(script, ["24"], error="repository")
        f.inspect(script, ["https://github.com/owner/repo/pull/24"], error="repository")
        f.inspect(script, ["feat/example", "--sync-pr", "24", "--expected-head", f.head,
                           "--default-sha", f.base], error="repository")
        f.inspect(script, ["feat/example"], CLASSIFY)

    def later_layer(f):
        f.implementation(layers=("core", "ui"), issues="core: 11\nui: 12\n",
                         contracts=f.contract("core"))
        f.state["issues"] = {"11": "CLOSED", "12": "OPEN"}
        f.trees = []  # Keep the first-layer ref but remove its worktree evidence.
        f.branch("feat/example-ui")
        f.folder(layers=("core", "ui"), issues="core: 11\nui: 12\n",
                 contracts=f.contract("core") + f.contract("ui"))
        f.write("ui.py", "fixture = True\n")
        head = f.commit("evaluate and review next layer")
        f.tree("feat/example-ui")
        return head

    @test("B3: folder selects first-open-layer contract ahead of retained first-layer snapshot")
    def first_open_artifacts(f):
        head = later_layer(f)
        branch_result = f.inspect(script, ["feat/example-ui"], CLASSIFY)
        # Requested re-evaluation must keep validating the selected UI head.
        branch_reeval = f.inspect(script, ["feat/example-ui", "--reevaluate-head", head],
                                  "Phase 3: Evaluation (fresh evaluator)")
        folder_reeval = f.inspect(script, ["feat-example", "--reevaluate-head", head],
                                  "Phase 3: Evaluation (fresh evaluator)")
        assert folder_reeval == branch_reeval, "re-evaluation input changed selected layer"
        folder_result = f.inspect(script, ["feat-example"], CLASSIFY)
        assert folder_result == branch_result, "folder input selected stale first-layer artifacts"

    def inherited_archive_with_default_drift(f, branches):
        inherited_archive(f, branches)
        default_tree = f.temp / "default-worktree"
        f.git("worktree", "add", "-q", str(default_tree), "main")
        f.write("openspec/changes/archive/feat-onboarding/sprint-contract.md",
                "# Contract\n" + f.contract() + "\nDefault-only correction\n", root=default_tree)
        updated = f.commit("correct archived contract on default branch", default_tree)
        f.git("update-ref", "refs/remotes/origin/main", updated)

    @test("B1: default archive edits do not confer ownership on an unrelated fix branch")
    def inherited_branch_after_default_drift(f):
        inherited_archive_with_default_drift(f, ["fix/onboarding"])
        f.inspect(script, ["fix/onboarding"], "Reconstruct change folder", "unresolved")

    @test("B1: legacy folder keeps change fallback after default archive edits")
    def inherited_folder_after_default_drift(f):
        inherited_archive_with_default_drift(f, ["fix/onboarding"])
        f.inspect(script, ["feat-onboarding"], "Phase 6: Cleanup", "change")

    @test("B1: default archive edits do not make inherited fix and chore branches ambiguous")
    def inherited_ambiguity_after_default_drift(f):
        inherited_archive_with_default_drift(f, ["fix/onboarding", "chore/onboarding"])
        f.inspect(script, ["feat-onboarding"], "Phase 6: Cleanup", "change")

    def squash_merged_legacy_fix(f, archived, issue_state):
        prefix = "openspec/changes/archive/" if archived else "openspec/changes/"
        f.implementation(branch="fix/example", playbook=None, prefix=prefix)
        default_tree = f.temp / "default-worktree"
        f.git("worktree", "add", "-q", str(default_tree), "main")
        f.git("merge", "--squash", "fix/example", cwd=default_tree)
        merged = f.commit("squash completed legacy fix", default_tree)
        f.git("update-ref", "refs/remotes/origin/main", merged)
        # The retained fix branch owns these artifacts even though squash made
        # their contents equal to the current default branch.
        f.state["issues"] = {"11": issue_state}
        f.pr("fix/example", "MERGED")

    for archived in (False, True):
        for issue_state in ("OPEN", "CLOSED"):
            for target in ("fix/example", "23", "feat-example"):
                @test("C1: squash-merged legacy fix retains close-out for "
                      + ("archived" if archived else "active") + " artifacts, "
                      + issue_state.lower() + " issue and " + target + " input")
                def merged_legacy_owner(f, archived=archived, issue_state=issue_state,
                                        target=target):
                    squash_merged_legacy_fix(f, archived, issue_state)
                    f.inspect(script, [target], "Phase 6: Close-out", "bug-fix")

    def assert_selected_overrides(f, head):
        f.pr("feat/example-ui")
        for target in ("feat-example", "feat/example-ui"):
            f.inspect(script, [target, "--reevaluate-head", head],
                      "Phase 3: Evaluation (fresh evaluator)")
            f.inspect(script, [target, "--sync-pr", "23", "--expected-head", head,
                               "--default-sha", f.base], "Requested sync")

    for target in ("feat-example", "feat/example"):
        @test("B3: selected UI handoff preempts table for " + target + " input")
        def selected_handoff(f, target=target):
            later_layer(f)
            f.write("openspec/changes/feat-example/handoff.md", "Resume UI check\n")
            head = f.commit("record next layer handoff")
            assert_selected_overrides(f, head)
            selected = f.inspect(script, ["feat/example-ui"], "Handoff: Resume UI check")
            routed = f.inspect(script, [target], "Handoff: Resume UI check")
            assert routed == selected, "input changed selected layer handoff"

    @test("B3: stale first-layer handoff does not preempt selected UI normal route")
    def stale_first_handoff(f):
        head = later_layer(f)
        first_tree = f.temp / "first-worktree"
        f.git("worktree", "add", "-q", str(first_tree), "feat/example")
        f.write("openspec/changes/feat-example/handoff.md", "Stale core check\n", root=first_tree)
        f.commit("record retained first layer handoff", first_tree)
        f.tree("feat/example", first_tree)
        assert_selected_overrides(f, head)
        selected = f.inspect(script, ["feat/example-ui"], CLASSIFY)
        routed = f.inspect(script, ["feat-example"], CLASSIFY)
        assert routed == selected, "stale first-layer handoff displaced selected UI route"

    @test("D1: missing brief reconstructs before unavailable tracker evidence")
    def missing_brief_before_tracker(f):
        f.implementation()
        (f.root / "openspec/changes/feat-example/scope-brief.md").unlink()
        f.state["issue_unavailable"] = True
        f.inspect(script, ["feat-example"], "Reconstruct Scope Brief")

    approval = "Reconstruct Scope Brief (design approval first)"

    def unapproved_design(f, root=None):
        # A /dev spec folder: design.md, no issues.md, and here no brief.
        directory = (root or f.root) / "openspec/changes/feat-example"
        (directory / "scope-brief.md").unlink()
        (directory / "issues.md").unlink()
        f.write("openspec/changes/feat-example/design.md", "# Design\n", root)

    @test("D2: missing brief with unapproved design in the worktree stops for design approval")
    def unapproved_design_worktree(f):
        f.implementation()
        unapproved_design(f)
        f.inspect(script, ["feat-example"], approval)

    @test("D2: missing brief with unapproved design on the branch ref stops for design approval")
    def unapproved_design_branch_ref(f):
        f.implementation()
        unapproved_design(f)
        f.commit("spec folder awaiting design approval")
        f.trees = []
        f.git("checkout", "-q", "main")
        f.state["branch"] = "main"
        f.inspect(script, ["feat/example"], approval)

    @test("D2: missing brief with a design.md directory on the branch ref reconstructs as in the worktree")
    def design_directory_branch_ref(f):
        f.implementation()
        unapproved_design(f)
        (f.root / "openspec/changes/feat-example/design.md").unlink()
        f.write("openspec/changes/feat-example/design.md/notes.md", "# Notes\n")
        f.commit("spec folder with a directory named design.md")
        f.inspect(script, ["feat/example"], "Reconstruct Scope Brief")
        f.trees = []
        f.git("checkout", "-q", "main")
        f.state["branch"] = "main"
        f.inspect(script, ["feat/example"], "Reconstruct Scope Brief")

    @test("D2: missing brief with unapproved design on the default ref stops for design approval")
    def unapproved_design_default_ref(f):
        f.folder()
        unapproved_design(f)
        spec = f.commit("spec folder awaiting design approval")
        f.git("update-ref", "refs/remotes/origin/main", spec)
        f.git("checkout", "-q", "--detach", f.base)
        f.inspect(script, ["feat-example"], approval)

    @test("D1: missing issue map enters issue creation with unavailable tracker")
    def missing_issues_before_tracker(f):
        f.implementation()
        (f.root / "openspec/changes/feat-example/issues.md").unlink()
        f.state["issue_unavailable"] = True
        f.inspect(script, ["feat-example"], "Phase 1: Issue creation")

    @test("D1: merged branch closes out before unavailable tracker evidence")
    def merged_before_tracker(f):
        f.implementation()
        f.pr(state="MERGED")
        f.state["issue_unavailable"] = True
        f.inspect(script, ["feat-example"], "Phase 6: Close-out")

    @test("D1: unambiguous unit handoff precedes unavailable tracker evidence")
    def single_unit_handoff_before_tracker(f):
        f.implementation()
        f.write("openspec/changes/feat-example/handoff.md", "Resume requested check\n")
        f.state["issue_unavailable"] = True
        f.inspect(script, ["feat-example"], "Handoff: Resume requested check")

    @test("D1: unavailable tracker cannot select among distinct layer handoffs")
    def ambiguous_unit_handoff_needs_tracker(f):
        later_layer(f)
        f.write("openspec/changes/feat-example/handoff.md", "Resume UI check\n")
        f.state["issue_unavailable"] = True
        f.inspect(script, ["feat-example"], error="gh issue")

    def merged_first_without_next_branch(f, handoff, keep_tree, playbook="change"):
        f.implementation(layers=("core", "ui"), issues="core: 11\nui: 12\n",
                         contracts=f.contract("core"), playbook=playbook)
        if handoff == "committed":
            f.write("openspec/changes/feat-example/handoff.md", "Stale core check\n")
            f.commit("record first layer handoff")
        f.trees = []
        f.git("checkout", "-q", "--detach")
        default_tree = f.temp / "default-worktree"
        f.git("worktree", "add", "-q", str(default_tree), "main")
        f.git("merge", "--squash", "feat/example", cwd=default_tree)
        default_handoff = default_tree / "openspec/changes/feat-example/handoff.md"
        if default_handoff.exists():
            f.git("rm", "-q", "-f", "openspec/changes/feat-example/handoff.md", cwd=default_tree)
        (default_tree / "openspec/changes/archive").mkdir(parents=True)
        f.git("mv", "openspec/changes/feat-example", "openspec/changes/archive/feat-example",
              cwd=default_tree)
        merged = f.commit("squash first layer and archive", default_tree)
        f.git("update-ref", "refs/remotes/origin/main", merged)
        if keep_tree:
            first_tree = f.temp / "first-worktree"
            f.git("worktree", "add", "-q", str(first_tree), "feat/example")
            f.tree("feat/example", first_tree)
            if handoff == "uncommitted":
                f.write("openspec/changes/feat-example/handoff.md", "Stale core check\n",
                        root=first_tree)
        f.state["issues"] = {"11": "CLOSED", "12": "OPEN"}
        f.pr("feat/example", "MERGED")
        if not keep_tree:
            f.git("branch", "-q", "-D", "feat/example")  # Phase 6 cleanup finished.

    for handoff, keep_tree in ((None, False), (None, True),
                               ("committed", False), ("committed", True),
                               ("uncommitted", True)):
        @test("B3: uncreated next layer with " + str(handoff) + " first-layer handoff and "
              + ("retained" if keep_tree else "no") + " first-layer worktree")
        def uncreated_next_layer(f, handoff=handoff, keep_tree=keep_tree):
            merged_first_without_next_branch(f, handoff, keep_tree)
            f.inspect(script, ["feat-example"],
                      "Phase 6: Close-out" if keep_tree else "Phase 2: Implementation")

    for variant in ("linear", "no layer headings", "incomplete map"):
        @test("F1: unambiguous handoff precedes " + variant + " parsing")
        def unambiguous_handoff_before_map(f, variant=variant):
            f.implementation()
            if variant == "linear":
                f.write("openspec/changes/feat-example/issues.md", "catalog: ABC-12\n")
            elif variant == "no layer headings":
                f.write("openspec/changes/feat-example/tasks.md", "# Tasks\n- [ ] Implement\n")
            else:
                f.write("openspec/changes/feat-example/issues.md", "# Issue map pending\n")
            f.write("openspec/changes/feat-example/handoff.md", "Resume requested check\n")
            f.inspect(script, ["feat-example"], "Handoff: Resume requested check")

    @test("F2: selected later snapshot missing issue map enters issue creation")
    def selected_later_missing_issues(f):
        later_layer(f)
        (f.root / "openspec/changes/feat-example/issues.md").unlink()
        f.commit("remove next layer issue map")
        f.inspect(script, ["feat-example"], "Phase 1: Issue creation")

    def retained_first_without_next_branch(f, handoff, playbook="change"):
        # The next layer has no branch yet and the default ref has no folder,
        # so only the retained first-layer worktree carries the change folder.
        first_tree = f.temp / "first-worktree"
        f.git("worktree", "add", "-q", "-b", "feat/example", str(first_tree), "main")
        f.folder(layers=("core", "ui"), issues="core: 11\nui: 12\n",
                 contracts=f.contract("core"), playbook=playbook, root=first_tree)
        f.write("example.py", "fixture = True\n", root=first_tree)
        if handoff == "committed":
            f.write("openspec/changes/feat-example/handoff.md", "Stale core check\n",
                    root=first_tree)
        f.commit("first layer implementation", first_tree)
        if handoff == "uncommitted":
            f.write("openspec/changes/feat-example/handoff.md", "Stale core check\n",
                    root=first_tree)
        f.tree("feat/example", first_tree)
        f.state["issues"] = {"11": "CLOSED", "12": "OPEN"}
        return first_tree

    for handoff in ("committed", "uncommitted"):
        for invoked in ("retained first-layer worktree", "main checkout"):
            @test("B3: selected next layer without snapshot ignores " + handoff
                  + " first-layer handoff from " + invoked)
            def no_default_snapshot(f, handoff=handoff, invoked=invoked):
                first_tree = retained_first_without_next_branch(f, handoff)
                cwd = first_tree if invoked.startswith("retained") else None
                output = f.inspect(script, ["feat-example"], "Phase 2: Implementation", cwd=cwd)
                assert "Stale core check" not in output, "stale first-layer handoff surfaced"

    @test("B3: selected next layer without snapshot keeps discovered folder from main checkout")
    def no_default_snapshot_main(f):
        retained_first_without_next_branch(f, None)
        f.inspect(script, ["feat-example"], "Phase 2: Implementation")

    def next_layer_branch(f, branch, start, worktree):
        # Create a later-layer branch at start with no implementation commit.
        if worktree:
            root = f.temp / (branch.replace("/", "-") + "-worktree")
            f.git("worktree", "add", "-q", "-b", branch, str(root), start)
            f.tree(branch, root)
        else:
            f.git("branch", branch, start)

    def assert_layer_branch_routes_like_folder(f, playbook):
        folder = f.inspect(script, ["feat-example"], "Phase 2: Implementation", playbook)
        branch = f.inspect(script, ["feat/example-ui"], "Phase 2: Implementation", playbook)
        assert branch == folder, "declared layer branch routed differently from folder input"

    def assert_undeclared_suffix_unowned(f):
        output = f.inspect(script, ["feat/example-extra"], "Reconstruct change folder",
                           "unresolved")
        assert "Playbook: change" not in output.splitlines(), "undeclared suffix borrowed folder"

    for playbook in ("change", "bug-fix"):
        @test("L1: declared next layer branch not yet created routes like folder after "
              + playbook + " first layer merged and archived")
        def uncreated_layer_branch(f, playbook=playbook):
            merged_first_without_next_branch(f, None, False, playbook)
            assert_layer_branch_routes_like_folder(f, playbook)

        for worktree in (False, True):
            @test("L1: declared next layer branch created from default without commits routes "
                  + "like folder after " + playbook + " first layer merged"
                  + (" (worktree)" if worktree else " (ref only)"))
            def fresh_layer_branch(f, playbook=playbook, worktree=worktree):
                merged_first_without_next_branch(f, None, False, playbook)
                next_layer_branch(f, "feat/example-ui", "refs/remotes/origin/main", worktree)
                assert_layer_branch_routes_like_folder(f, playbook)

        @test("L1: declared next layer branch without folder routes like folder held only by "
              + "unmerged " + playbook + " first-layer branch")
        def layer_branch_without_folder(f, playbook=playbook):
            retained_first_without_next_branch(f, None, playbook)
            next_layer_branch(f, "feat/example-ui", "main", True)
            assert_layer_branch_routes_like_folder(f, playbook)

    def ref_only_first_layer(f, playbook):
        # The first-layer branch is a local ref with no worktree, and it is the
        # only snapshot holding the folder: origin/main and the checkout lack it.
        f.branch("feat/example")
        f.folder(layers=("core", "ui"), issues="core: 11\nui: 12\n",
                 contracts=f.contract("core"), playbook=playbook)
        f.write("example.py", "fixture = True\n")
        f.commit("first layer implementation")
        f.git("checkout", "-q", "main")
        f.state["branch"] = "main"
        f.state["issues"] = {"11": "CLOSED", "12": "OPEN"}

    for playbook in ("change", "bug-fix"):
        for ui_branch in ("absent", "ref only", "worktree"):
            @test("L2: declared later layer branch (" + ui_branch + ") routes like folder held only "
                  + "by ref-only " + playbook + " first-layer branch")
            def ref_only_first_layer_branch(f, playbook=playbook, ui_branch=ui_branch):
                ref_only_first_layer(f, playbook)
                if ui_branch != "absent":
                    next_layer_branch(f, "feat/example-ui", "refs/remotes/origin/main",
                                      ui_branch == "worktree")
                assert_layer_branch_routes_like_folder(f, playbook)

    @test("L1: undeclared suffix branch does not borrow merged and archived first-layer folder")
    def undeclared_suffix_after_merge(f):
        merged_first_without_next_branch(f, None, False)
        next_layer_branch(f, "feat/example-extra", "refs/remotes/origin/main", True)
        assert_undeclared_suffix_unowned(f)

    @test("L1: undeclared suffix branch does not borrow folder held by unmerged first-layer branch")
    def undeclared_suffix_unmerged(f):
        retained_first_without_next_branch(f, None)
        next_layer_branch(f, "feat/example-extra", "main", True)
        assert_undeclared_suffix_unowned(f)

    def remote_only_head(f, remote):
        # The PR head exists only as refs/remotes/origin/<head>: no local
        # branch, no worktree, and no folder on the default ref.
        f.git("update-ref", "-d", "refs/heads/feat/example")
        if remote == "missing":
            f.git("update-ref", "-d", "refs/remotes/origin/feat/example")

    def remote_head_fixture(f, remote="match"):
        f.implementation()
        f.trees = []
        f.git("checkout", "-q", "main")
        f.state["branch"] = "main"
        tracked = f.head
        if remote == "stale":
            f.git("checkout", "-q", "feat/example")
            f.write("example.py", "fixture = 2\n")
            f.commit("newer PR head not yet fetched")
            f.git("checkout", "-q", "main")
        f.pr()
        f.git("update-ref", "refs/remotes/origin/feat/example", tracked)

    for target in ("23", "feat/example", "feat-example"):
        @test("N1: remote-tracking PR head routes like the local branch for " + target + " input")
        def remote_tracking_head(f, target=target):
            remote_head_fixture(f)
            local = f.inspect(script, [target], CLASSIFY)
            remote_only_head(f, "match")
            remote = f.inspect(script, [target], CLASSIFY)
            assert remote == local, "remote-tracking PR head changed the route"

        for remote in ("missing", "stale"):
            @test("N1: " + remote + " remote-tracking PR head is unavailable for " + target + " input")
            def remote_tracking_unavailable(f, target=target, remote=remote):
                remote_head_fixture(f, remote)
                remote_only_head(f, remote)
                f.inspect(script, [target], error="unavailable")

        @test("S1: requested sync needs the local branch head, not a matching remote-tracking ref, for "
              + target + " input")
        def sync_needs_local_head(f, target=target):
            remote_head_fixture(f)
            remote_only_head(f, "match")
            # Control: plain inspection still reads the matching remote-tracking head.
            f.inspect(script, [target], CLASSIFY)
            f.inspect(script, [target, "--sync-pr", "23", "--expected-head", f.head,
                               "--default-sha", f.base], error="sync interrupted")

    def ledger_fixture(f, record):
        f.implementation(prefix="openspec/changes/archive/")
        for n in (1, 2):
            f.write("later" + str(n) + ".py", "fixture = True\n")
            f.commit("later commit " + str(n))
        later = f.git("rev-list", f.base + "..feat/example").split()
        assert len(later) == 3, "fixture expected three later commits"
        for sha in later:
            matches = [o for o in f.git("rev-list", "--all", "--objects").split()
                       if o.startswith(sha[:6])]
            assert len(matches) == 1, "fixture prefix is not unique"
        f.pr()
        ledger = f.temp / "review-ledger.md"
        ledger.write_text("# Review ledger\n\n" + "".join(
            record(sha, i == len(later) - 1) for i, sha in enumerate(later)))
        return ["feat-example", "--ledger", str(ledger)]

    def inline(ref, value="no"):
        return ref + " behavioral: " + value + " — Review record only\n"

    def block(ref, value="no"):
        return "## " + ref + "\nbehavioral: " + value + "\n\n"

    for form, render in (("inline", inline), ("section", block)):
        for length in (7, 12):
            @test("N2: " + str(length) + "-char " + form + " ledger prefixes classify later commits")
            def abbreviated_ledger(f, render=render, length=length):
                args = ledger_fixture(f, lambda sha, last: render(sha[:length]))
                f.inspect(script, args, "Phase 5: Completion")

        @test("N2: 6-char " + form + " ledger prefix does not classify a later commit")
        def short_ledger(f, render=render):
            args = ledger_fixture(f, lambda sha, last: render(sha[:6] if last else sha))
            f.inspect(script, args, CLASSIFY)

        @test("N2: abbreviated " + form + " yes record outweighs full-SHA no record")
        def abbreviated_yes(f, render=render):
            args = ledger_fixture(f, lambda sha, last: render(sha)
                                  + (render(sha[:7], "yes") if last else ""))
            f.inspect(script, args, CLASSIFY)

    for issue_state in ("OPEN", "CLOSED"):
        for target in ("feat-example", "feat/example", "23"):
            @test("W1: merged local branch without a worktree closes out for "
                  + issue_state.lower() + " issue and " + target + " input")
            def merged_branch_only(f, issue_state=issue_state, target=target):
                f.implementation()
                f.trees = []
                f.git("checkout", "-q", "main")  # The local branch remains, unattached.
                f.state["branch"] = "main"
                f.state["issues"] = {"11": issue_state}
                f.pr(state="MERGED")
                f.inspect(script, [target], "Phase 6: Close-out")

    def proposal_fixture(f, proposal, prefix="openspec/changes/"):
        f.branch("feat/example")
        directory = prefix + "feat-example/"
        f.write(directory + "tasks.md", "# Tasks\n\n## :catalog\n- [ ] Implement\n")
        if proposal:
            f.write(directory + proposal, "# Proposal\n")
        f.commit("folder without a brief")
        f.git("checkout", "-q", "main")
        f.state["branch"] = "main"

    for prefix in ("openspec/changes/", "openspec/changes/archive/"):
        for proposal, step, playbook in (
                (None, "Reconstruct change folder", "unresolved"),
                ("proposal.md/child", "Reconstruct change folder", "unresolved"),
                ("proposal.md", "Reconstruct Scope Brief", "change")):
            @test("A1: proposal " + str(proposal) + " under " + prefix + " routes by object type")
            def proposal_object(f, proposal=proposal, step=step, playbook=playbook, prefix=prefix):
                proposal_fixture(f, proposal, prefix)
                f.inspect(script, ["feat/example"], step, playbook)

    for directory in (False, True):
        @test("A2: inherited proposal " + ("directory with changed children" if directory else "absent")
              + " confers no ownership")
        def inherited_tree(f, directory=directory):
            folder = "openspec/changes/feat-onboarding/"
            f.write(folder + "tasks.md", "# Tasks\n\n## :catalog\n- [ ] Implement\n")
            f.write(folder + "scope-brief.md", "Playbook: change\n")
            if directory:
                f.write(folder + "proposal.md/base", "base\n")
            base = f.commit("default folder")
            f.git("update-ref", "refs/remotes/origin/main", base)
            f.branch("fix/onboarding")
            if directory:
                f.write(folder + "proposal.md/child", "child\n")
            f.write("example.py", "fixture = True\n")
            f.commit("implementation")
            f.git("checkout", "-q", "main")
            f.state["branch"] = "main"
            refs = f.git("for-each-ref")
            # The brief makes this a verified folder, so only the comparison decides.
            f.inspect(script, ["fix/onboarding"], "Reconstruct change folder", "unresolved")
            assert f.git("for-each-ref") == refs, "inspection changed refs"

    @test("P1: exact attached path with spaces, beside a similarly named branch and unusable entries")
    def attached_path(f):
        f.implementation()
        f.git("checkout", "-q", "main")
        f.state["branch"] = "main"
        wanted = f.temp / "work tree with spaces"
        other = f.temp / "work tree with spaces extra"
        f.git("worktree", "add", "-q", str(wanted), "feat/example")
        f.git("worktree", "add", "-q", "-b", "feat/example-extra", str(other), "main")
        f.tree("feat/example", wanted)
        (git_dir(f, other) / "MERGE_HEAD").write_text(f.base + "\n")
        f.inspect(script, ["feat-example"], CLASSIFY)
        (git_dir(f, wanted) / "MERGE_HEAD").write_text(f.base + "\n")
        f.inspect(script, ["feat-example"], error="sync interrupted")
        shutil.rmtree(wanted)  # Now prunable: no usable path, and nothing prunes it.
        f.trees = []
        f.inspect(script, ["feat-example"], CLASSIFY)
        assert str(wanted) in f.git("worktree", "list", "--porcelain"), "inspection pruned a worktree"

    @test("P5: a worktree path with a carriage return still stops for its merge in progress")
    def carriage_return_path(f):
        f.implementation()
        f.git("checkout", "-q", "main")
        f.state["branch"] = "main"
        odd = f.temp / "odd\rpath"
        f.git("worktree", "add", "-q", str(odd), "feat/example")
        marker = Path(f.git("-C", str(odd), "rev-parse", "--absolute-git-dir")) / "MERGE_HEAD"
        marker.write_text(f.base + "\n")
        f.inspect(script, ["feat-example"], error="sync interrupted")

    @test("P5: a repository path with a newline and a trailing space still stops for its merge in progress")
    def newline_path(f):
        f.implementation()
        odd = f.temp / "re\npo "
        f.root.rename(odd)
        f.root, f.trees = odd, []
        (odd / ".git/MERGE_HEAD").write_text(f.base + "\n")
        f.inspect(script, ["feat-example"], error="sync interrupted")

    def requested_sync(f):
        return ["feat-example", "--sync-pr", "23", "--expected-head", f.head, "--default-sha", f.base]

    @test("P15: a requested sync sees an untracked file the user's settings hide")
    def hidden_untracked(f):
        f.implementation()
        f.pr()
        f.git("config", "status.showUntrackedFiles", "no")
        f.inspect(script, requested_sync(f), "Requested sync")
        f.write("stray.txt", "local\n")
        f.inspect(script, requested_sync(f), error="sync needs a clean worktree")

    @test("P15: a requested sync sees a submodule change the user's settings hide")
    def hidden_submodule(f):
        f.implementation()
        f.git("-c", "protocol.file.allow=always", "clone", "-q", str(f.root), str(f.root / "sub"))
        f.git("add", "sub")
        f.commit("submodule")
        f.head = f.git("rev-parse", "HEAD")
        f.pr()
        f.git("config", "diff.ignoreSubmodules", "all")
        f.inspect(script, requested_sync(f), "Requested sync")
        f.git("config", "status.showUntrackedFiles", "no", cwd=f.root / "sub")
        f.write("stray.txt", "local\n", f.root / "sub")
        f.inspect(script, requested_sync(f), error="sync needs a clean worktree")
        (f.root / "sub/stray.txt").unlink()
        f.inspect(script, requested_sync(f), "Requested sync")
        f.git("checkout", "-q", "--detach", f.base, cwd=f.root / "sub")
        f.inspect(script, requested_sync(f), error="sync needs a clean worktree")

    @test("P15: a requested sync sees a submodule switched to a branch with no commit")
    def orphan_submodule(f):
        f.implementation()
        sub = f.root / "sub"
        f.git("clone", "-q", str(f.root), str(sub))
        f.git("add", "sub")
        f.commit("submodule")
        f.head = f.git("rev-parse", "HEAD")
        f.pr()
        f.inspect(script, requested_sync(f), "Requested sync")
        f.git("switch", "-q", "--orphan", "scratch", cwd=sub)
        assert not f.git("status", "--porcelain", "--ignore-submodules=none"), "control: status shows the change"
        f.inspect(script, requested_sync(f), error="sync needs a clean worktree")

    @test("P15: a requested sync sees a change in a nested submodule its parent hides")
    def hidden_nested_submodule(f):
        f.implementation()
        middle, inner = f.root / "sub", f.root / "sub/inner"
        f.git("clone", "-q", str(f.root), str(middle))
        f.git("clone", "-q", str(f.root), str(inner))
        f.git("config", "-f", ".gitmodules", "submodule.inner.path", "inner", cwd=middle)
        f.git("config", "-f", ".gitmodules", "submodule.inner.url", "../inner", cwd=middle)
        f.git("config", "-f", ".gitmodules", "submodule.inner.ignore", "all", cwd=middle)
        f.git("add", "-f", ".gitmodules", "inner", cwd=middle)
        f.commit("inner", middle)
        f.git("add", "sub")
        f.commit("submodule")
        f.head = f.git("rev-parse", "HEAD")
        f.pr()
        f.inspect(script, requested_sync(f), "Requested sync")
        f.write("stray.txt", "local\n", inner)
        assert not f.git("status", "--porcelain", "--ignore-submodules=none"), "control: the parent shows the change"
        f.inspect(script, requested_sync(f), error="sync needs a clean worktree")

    @test("P15: a requested sync refuses an edit core.ignoreStat hides")
    def ignored_stat(f):
        f.implementation()
        f.pr()
        f.git("config", "core.ignoreStat", "true")
        f.git("checkout", "-q", "main")
        f.git("checkout", "-q", "feat/example")
        f.write("example.py", "edited = True\n")
        assert not f.git("status", "--porcelain"), "control: status shows the edit"
        f.inspect(script, requested_sync(f), error="sync needs a clean worktree")

    @test("P15: a requested sync accepts a sparse checkout, but not a file present despite its skip flag")
    def sparse(f):
        f.implementation()
        f.pr()
        f.git("update-index", "--skip-worktree", "README.md")
        (f.root / "README.md").unlink()
        f.inspect(script, requested_sync(f), "Requested sync")
        f.write("README.md", "edited\n")
        assert not f.git("status", "--porcelain"), "control: status shows the edit"
        f.inspect(script, requested_sync(f), error="sync needs a clean worktree")

    @test("P16: a submodule's checkout is read where it is, not in its git directory")
    def submodule_checkout(f):
        f.implementation()
        outer = f.temp / "outer"
        f.git("init", "-q", "-b", "main", str(outer), cwd=f.temp)
        f.git("-c", "protocol.file.allow=always", "submodule", "--quiet", "add", str(f.root), "sub", cwd=outer)
        f.root, f.trees = outer / "sub", []
        f.git("fetch", "-q", "origin", "main:refs/remotes/origin/main")
        f.pr()
        f.inspect(script, ["feat-example"], CLASSIFY)
        f.write("openspec/changes/feat-example/handoff.md", "Resume here\n")
        f.inspect(script, ["feat-example"], "Handoff: Resume here")

    @test("P16: a checkout with a separate git directory is read, or reported when it can't be found")
    def separate_git_dir(f):
        f.implementation()
        f.pr()
        f.git("init", "-q", "--separate-git-dir", str(f.temp / "metadata"))
        f.write("openspec/changes/feat-example/handoff.md", "Resume here\n")
        f.inspect(script, ["feat-example"], "Handoff: Resume here")
        f.git("worktree", "add", "-q", "-b", "feat/other", str(f.temp / "linked"), "main")
        f.inspect(script, ["feat-example"], error="can't locate the checkout of feat/example", cwd=f.temp / "linked")

    for configured in (False, True):
        @test("P16: a separate git directory named .git is not its checkout" + (", from a linked worktree" if configured else ""))
        def separate_dot_git(f, configured=configured):
            f.implementation()
            f.pr()
            (f.temp / "storage").mkdir()
            f.git("init", "-q", "--separate-git-dir", str(f.temp / "storage/.git"))
            f.write("openspec/changes/feat-example/handoff.md", "Resume here\n")
            at = None
            if configured:
                at = f.temp / "linked"
                f.git("worktree", "add", "-q", "-b", "feat/other", str(at), "main")
                f.git("config", "extensions.worktreeConfig", "true")
                f.git("config", "--worktree", "core.worktree", str(f.root))
            f.inspect(script, ["feat-example"], "Handoff: Resume here", cwd=at)

    @test("P17: a branch that only moves a submodule has an implementation, whatever the user's diff settings")
    def submodule_only(f):
        sub = f.root / "dep"
        f.git("clone", "-q", str(f.root), str(sub))
        f.git("add", "dep")
        f.base = f.commit("dependency")
        f.git("update-ref", "refs/remotes/origin/main", f.base)
        f.branch("feat/example")
        f.folder(contracts="")
        f.git("-c", "commit.gpgsign=false", "commit", "-q", "--allow-empty", "-m", "newer", cwd=sub)
        f.commit("move the dependency")
        f.tree("feat/example")
        f.git("config", "diff.ignoreSubmodules", "all")
        f.inspect(script, ["feat-example"], "Phase 3: Evaluation (start)")

    @test("P17: a checked-out branch in a partial clone is routed without its base's file contents")
    def partial_checkout(f):
        f.implementation()
        f.write("README.md", "Changed\n")
        f.head = f.commit("change an existing file")
        f.git("config", "uploadpack.allowFilter", "true")
        clone = f.temp / "partial"
        f.git("clone", "-q", "--filter=blob:none", "file://" + str(f.root), str(clone), cwd=f.temp)
        f.git("update-ref", "refs/remotes/origin/main", f.base, cwd=clone)
        f.pr()
        f.root, f.trees = clone, []
        f.inspect(script, ["feat-example"], CLASSIFY)

    @test("P17: a change with its own folder needs nothing from the default branch's folder listing")
    def missing_listing(f):
        f.implementation()
        f.git("checkout", "-q", "main")
        f.folder("feat-previous", prefix="openspec/changes/archive/")
        f.base = f.commit("previous change")
        f.git("checkout", "-q", "feat/example")
        f.git("config", "uploadpack.allowFilter", "true")
        clone = f.temp / "partial"
        f.git("clone", "-q", "--filter=tree:3", "file://" + str(f.root), str(clone), cwd=f.temp)
        f.git("update-ref", "refs/remotes/origin/main", f.base, cwd=clone)
        f.pr()
        f.root, f.trees = clone, []
        for target in ("feat-example", "feat/example", "23"):
            f.inspect(script, [target], CLASSIFY)

    @test("P17: a branch that only shares the prefix needn't be readable, but a declared layer must be")
    def sibling_missing(f):
        f.implementation(layers=("catalog", "api"), issues="catalog: 11\napi: 12\n")
        for name in ("feat/example-extra", "feat/example-api"):
            f.git("checkout", "-q", "-b", name, "main")
            f.write(name + ".txt", "x\n")
            f.commit(name)
        f.git("checkout", "-q", "feat/example")
        f.git("config", "uploadpack.allowFilter", "true")
        clone = f.temp / "partial"
        f.git("clone", "-q", "--filter=tree:0", "file://" + str(f.root), str(clone), cwd=f.temp)
        f.git("update-ref", "refs/remotes/origin/main", f.base, cwd=clone)
        f.pr()
        f.state["issues"]["12"] = "OPEN"
        f.root, f.trees = clone, []
        f.git("cat-file", "-p", f.base + "^{tree}")  # The merge base, for the implementation check.
        f.git("update-ref", "refs/heads/feat/example-extra", "refs/remotes/origin/feat/example-extra")
        for target in ("feat-example", "feat/example", "23"):
            f.inspect(script, [target], CLASSIFY)
        f.git("update-ref", "refs/heads/feat/example-api", "refs/remotes/origin/feat/example-api")
        f.inspect(script, ["feat-example"], error="unavailable evidence")

    @test("P17: the same holds once the first layer's branch is gone")
    def sibling_missing_later_layer(f):
        f.implementation("feat/example-api", layers=("catalog", "api"), issues="catalog: 11\napi: 12\n",
                         contracts=f.contract("api"))
        f.git("checkout", "-q", "-b", "feat/example-extra", "main")
        f.write("extra.txt", "x\n")
        f.commit("unrelated")
        f.git("checkout", "-q", "feat/example-api")
        f.git("config", "uploadpack.allowFilter", "true")
        clone = f.temp / "partial"
        f.git("clone", "-q", "--filter=tree:0", "file://" + str(f.root), str(clone), cwd=f.temp)
        f.git("update-ref", "refs/remotes/origin/main", f.base, cwd=clone)
        f.pr("feat/example-api")
        f.state["issues"] = {"11": "CLOSED", "12": "OPEN"}
        f.root, f.trees = clone, []
        f.git("cat-file", "-p", f.base + "^{tree}")
        f.inspect(script, ["feat-example"], CLASSIFY)
        f.git("update-ref", "refs/heads/feat/example-extra", "refs/remotes/origin/feat/example-extra")
        f.inspect(script, ["feat-example"], CLASSIFY)

    @test("P13: a caller's literal pathspecs don't turn change-folder commits into an implementation")
    def literal_pathspecs(f):
        f.branch("feat/example")
        f.folder()
        f.head = f.commit("change folder only")
        f.tree("feat/example")
        f.env["GIT_LITERAL_PATHSPECS"] = "1"
        f.inspect(script, ["feat-example"], "Phase 2: Implementation")

    for missing, kept in (("files", "blob:none"), ("folders", "tree:4")):
        @test("P17: a layer branch is resolved without the unrelated " + missing + " a partial clone lacks")
        def unrelated_missing(f, kept=kept):
            # Files are missing from the branch's own sparse checkout; folders
            # only from the default branch, since a checkout fetches its own.
            on_branch = kept == "blob:none"
            previous = lambda: (f.folder("feat-previous", prefix="openspec/changes/archive/"), f.commit("previous change"))[1]
            if on_branch:
                f.base = previous()
            f.branch("feat/example-api")
            f.folder(layers=("api",), issues="api: 11\n", contracts=f.contract("api"))
            f.write("example.py", "fixture = True\n")
            f.head = f.commit("implementation")
            if not on_branch:
                f.git("checkout", "-q", "main")
                f.base = previous()
                f.git("checkout", "-q", "feat/example-api")
            f.git("config", "uploadpack.allowFilter", "true")
            clone = f.temp / "partial"
            f.git("clone", "-q", *(["--sparse"] if on_branch else []), "--filter=" + kept, "file://" + str(f.root), str(clone), cwd=f.temp)
            if on_branch:
                f.git("sparse-checkout", "set", "openspec/changes/feat-example", cwd=clone)
            f.git("update-ref", "refs/remotes/origin/main", f.base, cwd=clone)
            f.pr("feat/example-api")
            f.root, f.trees = clone, []
            f.inspect(script, ["feat/example-api"], CLASSIFY)

    @test("P15: a requested sync doesn't start a configured file monitor")
    def file_monitor(f):
        f.implementation()
        f.pr()
        monitor, started = f.temp / "monitor", f.temp / "started"
        monitor.write_text("#!/bin/sh\n: > '" + str(started) + "'\nprintf 'token\\0/\\0'\n")
        monitor.chmod(0o755)
        f.git("config", "core.fsmonitor", str(monitor))
        f.git("status", "--porcelain")
        assert started.exists(), "control: status never ran the monitor"
        started.unlink()
        f.inspect(script, requested_sync(f), "Requested sync")
        assert not started.exists(), "inspection started the file monitor"
        # The same setting handed down by `git -c`, as to an alias, wins over the repository's.
        f.env["GIT_CONFIG_PARAMETERS"] = "'core.fsmonitor=" + str(monitor) + "'"
        f.inspect(script, requested_sync(f), "Requested sync")
        assert not started.exists(), "inspection started an inherited file monitor"

    @test("P6: a tag named like the branch doesn't hide the branch")
    def same_name_tag(f):
        f.implementation()
        f.pr(state="MERGED")
        f.git("checkout", "-q", "main")
        f.trees = []
        f.state["branch"] = "main"
        f.git("tag", "feat/example", "refs/heads/feat/example")
        f.inspect(script, ["feat-example"], "Phase 6: Close-out")

    @test("P7: inspecting a partial clone fetches nothing and reports the missing objects")
    def partial_clone(f):
        f.implementation()
        f.git("checkout", "-q", "main")
        f.git("config", "uploadpack.allowFilter", "true")
        clone = f.temp / "partial"
        f.git("clone", "-q", "--filter=blob:none", "file://" + str(f.root), str(clone), cwd=f.temp)
        f.git("update-ref", "refs/heads/feat/example", "refs/remotes/origin/feat/example", cwd=clone)
        f.root, f.trees = clone, []
        f.state["branch"] = "main"
        f.inspect(script, ["feat-example"], error="unavailable evidence")

    @test("P5: the documented implementation lookup answers in a partial clone without fetching")
    def documented_lookup(f):
        f.implementation()
        f.write("README.md", "Changed\n")
        f.commit("change an existing file")
        f.git("checkout", "-q", "main")
        f.git("config", "uploadpack.allowFilter", "true")
        clone = f.temp / "partial"
        f.git("clone", "-q", "--no-checkout", "--filter=blob:none", "file://" + str(f.root), str(clone), cwd=f.temp)
        f.git("update-ref", "refs/heads/feat/example", "refs/remotes/origin/feat/example", cwd=clone)
        text = (Path(script).resolve().parent.parent / "references/lifecycle.md").read_text()
        command = re.search(r"`(GIT_NO_LAZY_FETCH=1 git --no-literal-pathspecs diff [^`]*refs/heads/<branch> [^`]*)`", text)[1]
        command = command.replace("<default>", "main").replace("<branch>", "feat/example")
        before = SNAPSHOT(clone)
        result = subprocess.run(["bash", "-c", command], cwd=clone, env=f.env, capture_output=True, text=True)
        assert result.returncode == 0 and result.stdout.split() == ["README.md", "example.py"], result.stdout + result.stderr
        assert SNAPSHOT(clone) == before, "the lookup wrote to the clone"
        # Exclusions keep their meaning for a caller that sets literal pathspecs.
        f.git("branch", "-q", "feat/docs", "main")
        f.git("checkout", "-q", "feat/docs")
        f.folder("feat-docs")
        f.commit("change folder only")
        f.git("update-ref", "refs/remotes/origin/main", f.base)
        result = subprocess.run(["bash", "-c", command.replace("feat/example", "feat/docs")], cwd=f.root,
                                env=dict(f.env, GIT_LITERAL_PATHSPECS="1"), capture_output=True, text=True)
        assert result.returncode == 0 and not result.stdout, result.stdout + result.stderr

    def wrap_git(f, body):
        # `$real` is git itself; `body` handles calls it wants to change.
        (f.bin / "git").write_text("#!/usr/bin/env bash\nreal='" + f.real_git + "'\n" + body + '\nexec "$real" "$@"\n')

    def inherited_legacy(f):
        f.folder("feat-onboarding")
        base = f.commit("default folder")
        f.git("update-ref", "refs/remotes/origin/main", base)
        f.branch("fix/onboarding")
        f.write("example.py", "fixture = True\n")
        f.commit("implementation")
        f.git("checkout", "-q", "main")
        f.state["branch"] = "main"
        return base

    @test("P8: a failed read of the inherited snapshot is unavailable, never ownership")
    def failed_inherited_read(f):
        base = inherited_legacy(f)
        f.inspect(script, ["fix/onboarding"], "Reconstruct change folder", "unresolved")
        wrap_git(f, '[ "$1" = ls-tree ] && [ "$2" = -z ] && [ "$3" = ' + base + " ] && { echo injected >&2; exit 128; }")
        f.inspect(script, ["fix/onboarding"], error="unavailable evidence")

    @test("P9: a branch that moves between listing and reading can't mix two commits")
    def moving_ref(f):
        f.branch("feat/example")
        folder = "openspec/changes/feat-example/"
        f.write(folder + "proposal.md", "# Proposal\n")
        f.write(folder + "tasks.md", "# Tasks\n\n## :catalog\n")
        first = f.commit("files")
        shutil.rmtree(f.root / folder)
        f.write(folder + "proposal.md/child", "child\n")
        f.write(folder + "tasks.md", "# Moved\n")
        second = f.commit("tree")
        f.git("checkout", "-q", "main")
        f.state["branch"] = "main"
        # The branch lists as the first commit; any later read by ref name sees the second.
        wrap_git(f, 'echo "$*" >>"' + str(f.temp / "reads") + '"\n'
                 + 'if [ "$1" = ls-tree ] && [ "$3" = refs/heads/feat/example ]; then exec "$real" ls-tree -z ' + first
                 + ' "${@:4}"; fi\ncase "$*" in *refs/heads/feat/example:*) exec "$real" "${@//refs\\/heads\\/feat\\/example/' + second + '}" ;; esac')
        f.inspect(script, ["feat-example"], "Reconstruct Scope Brief")
        reads = (f.temp / "reads").read_text()
        assert "cat-file blob " in reads and "refs/heads/feat/example:" not in reads, "content read by ref name: " + reads

    @test("P10: a submodule at the design path is not a design")
    def design_gitlink(f):
        f.branch("feat/example")
        folder = "openspec/changes/feat-example/"
        f.write(folder + "proposal.md", "# Proposal\n")
        f.write(folder + "tasks.md", "# Tasks\n\n## :catalog\n")
        f.git("add", ".")
        f.git("update-index", "--add", "--cacheinfo", "160000," + f.base + "," + folder + "design.md")
        f.git("-c", "commit.gpgsign=false", "-c", "core.hooksPath=/dev/null", "commit", "-q", "-m", "gitlink")
        f.git("checkout", "-q", "-f", "main")
        f.state["branch"] = "main"
        f.inspect(script, ["feat-example"], "Reconstruct Scope Brief")

    @test("P11: a tag named like the default remote ref doesn't replace it")
    def default_ref_tag(f):
        f.implementation()
        f.pr()
        f.git("tag", "origin/main", "HEAD")
        f.inspect(script, ["feat-example"], CLASSIFY)

    for occupant in ("plain folder", "another repository"):
        @test("P12: a worktree path now holding a " + occupant + " is not a checkout")
        def reused_path(f, occupant=occupant):
            f.implementation()
            f.pr()
            f.git("checkout", "-q", "main")
            f.state["branch"], f.trees = "main", []
            linked = f.temp / "linked"
            f.git("worktree", "add", "-q", "--lock", str(linked), "feat/example")
            linked.rename(f.temp / "moved")
            if occupant == "another repository":
                f.git("init", "-q", str(linked))
            f.write("openspec/changes/feat-example/scope-brief.md", "Playbook: bug-fix\n", linked)
            f.write("openspec/changes/feat-example/handoff.md", "unrelated\n", linked)
            f.inspect(script, ["feat-example"], CLASSIFY)

    @test("P12: a worktree path now holding another worktree of this repository is not that checkout")
    def swapped_worktree(f):
        f.implementation()
        f.pr()
        f.git("checkout", "-q", "main")
        f.state["branch"], f.trees = "main", []
        linked, other = f.temp / "linked", f.temp / "other-tree"
        f.git("worktree", "add", "-q", "--lock", str(linked), "feat/example")
        f.git("worktree", "add", "-q", "-b", "feat/other", str(other), "main")
        linked.rename(f.temp / "moved")
        other.rename(linked)
        f.write("openspec/changes/feat-example/scope-brief.md", "Playbook: bug-fix\n", linked)
        f.write("openspec/changes/feat-example/handoff.md", "unrelated\n", linked)
        f.inspect(script, ["feat-example"], CLASSIFY)

    @test("P14: a remote-only PR is read at its verified head, even if a fetch moves the ref")
    def moving_remote_ref(f):
        f.implementation()
        f.pr()
        head = f.git("rev-parse", "HEAD")
        f.write("openspec/changes/feat-example/handoff.md", "unverified head\n")
        moved = f.commit("later push")
        f.git("checkout", "-q", "main")
        f.state["branch"], f.trees = "main", []
        f.git("update-ref", "refs/remotes/origin/feat/example", head)
        f.git("branch", "-q", "-D", "feat/example")
        # The ref verifies at the PR head, then any listing by name sees the later push.
        wrap_git(f, '[ "$1" = ls-tree ] && exec "$real" "${@/refs\\/remotes\\/origin\\/feat\\/example/' + moved + '}"')
        f.inspect(script, ["feat/example"], CLASSIFY)

    @test("P13: a caller's repository variables don't redirect the inspection")
    def caller_variables(f):
        f.implementation()
        other = f.temp / "other"
        f.git("init", "-q", str(other))
        f.env["GIT_DIR"] = str(other / ".git")
        try:
            result = subprocess.run(["bash", str(script), "feat-example"], cwd=f.root, env=dict(
                f.env, PATH=str(f.bin) + os.pathsep + f.env["PATH"], DEV_STATE_REAL_GIT=f.real_git,
                DEV_STATE_FIXTURE=str(f.temp / "fixture.json"), DEV_STATE_CALLS=str(f.temp / "calls"),
                DEV_STATE_VIOLATIONS=str(f.temp / "violations")),
                text=True, capture_output=True, timeout=30, input=(f.temp / "fixture.json").write_text(json.dumps(f.state)) and "")
        finally:
            del f.env["GIT_DIR"]
        assert "Step: " + CLASSIFY in result.stdout.splitlines(), result.stdout + result.stderr

    @test("P4: an unrelated worktree with a non-UTF-8 path doesn't break inspection")
    def undecodable_path(f):
        f.implementation()
        (f.bin / "git").unlink()  # The proxy decodes output; use the real git.
        odd = os.fsencode(f.temp) + b"/odd-\xff"
        subprocess.run([b"git", b"-C", os.fsencode(f.root), b"worktree", b"add", b"-q", b"-b", b"feat/other", odd, b"main"],
                       check=True, capture_output=True, env=f.env)
        f.inspect(script, ["feat-example"], CLASSIFY)

    @test("P2: detached checkout leaves only the local branch as evidence")
    def detached_checkout(f):
        f.implementation()
        f.git("checkout", "-q", "--detach")
        f.state["branch"] = "main"
        f.pr(state="MERGED")
        # A merge in the detached checkout isn't the branch's.
        (f.root / ".git/MERGE_HEAD").write_text(f.base + "\n")
        f.inspect(script, ["feat-example"], "Phase 6: Close-out")

    @test("P3: unproxied git leaves every file, including .git, with the same content and mtime")
    def no_cache(f):
        f.implementation()
        f.pr()
        (f.bin / "git").unlink()  # The helper runs the real git; wt stays a tripwire.

        def state():
            return {str(p.relative_to(f.root)): (p.lstat().st_mtime_ns, p.read_bytes() if p.is_file() else None)
                    for p in f.root.rglob("*")}

        before = state()
        f.inspect(script, ["feat-example"], CLASSIFY)
        assert state() == before, "inspection changed repository metadata"

    # Routing step 1 precedes every GitHub read: a real unfinished journal or
    # MERGE_HEAD in the change's worktree is reported with GitHub unavailable.
    def git_dir(f, root):
        return Path(f.git("rev-parse", "--path-format=absolute", "--git-dir", cwd=root))

    def unfinished_journal(f):
        journal = (Path(f.git("rev-parse", "--path-format=absolute", "--git-common-dir"))
                   / "team/changes/feat-example/sync-progress")
        journal.parent.mkdir(parents=True)
        journal.write_text("expected " + f.head + "\n")

    def change_merge_in_progress(f):
        (git_dir(f, f.root) / "MERGE_HEAD").write_text(f.base + "\n")

    outages = (("gh repo view", "repo_unavailable"), ("gh pr list/view", "gh_unavailable"))
    for outage, key in outages:
        for target in ("feat-example", "feat/example"):
            for label, interrupt in (("unfinished sync journal", unfinished_journal),
                                     ("change worktree MERGE_HEAD", change_merge_in_progress)):
                @test("I1: " + label + " reports sync interrupted with " + outage
                      + " unavailable for " + target + " input")
                def interrupted_without_github(f, key=key, target=target, interrupt=interrupt):
                    f.implementation()
                    f.pr()
                    interrupt(f)
                    f.state[key] = True
                    f.inspect(script, [target], error="sync interrupted")

        @test("I1: no interrupted sync with " + outage + " unavailable still fails unavailable")
        def unavailable_without_interrupt(f, key=key):
            f.implementation()
            f.state[key] = True
            f.inspect(script, ["feat-example"], error="unavailable", absent="sync interrupted")

    for outage, key in (("available", None),) + outages:
        @test("I1: MERGE_HEAD in undeclared sibling feat/example-extra worktree is not this change's sync, GitHub "
              + outage)
        def sibling_merge_in_progress(f, key=key):
            f.implementation()
            sibling = f.temp / "sibling"
            f.git("worktree", "add", "-q", "-b", "feat/example-extra", str(sibling), "main")
            f.tree("feat/example-extra", sibling)
            (git_dir(f, sibling) / "MERGE_HEAD").write_text(f.base + "\n")
            if key is None:
                f.inspect(script, ["feat-example"], CLASSIFY)
                return
            f.state[key] = True
            for target in ("feat-example", "feat/example"):
                f.inspect(script, [target], error="unavailable", absent="sync interrupted")

    # Declared layer branch input names the change it belongs to: its sync
    # journal and the change's worktrees are checked before any GitHub read.
    def declared_api_layer(f, api_branch):
        f.implementation(layers=("core", "api"), issues="core: 11\napi: 12\n",
                         contracts=f.contract("core"))
        f.pr()
        if api_branch == "fresh from default, ref only":
            # The folder is verified only on feat/example.
            next_layer_branch(f, "feat/example-api", "main", False)
        else:
            # The api branch carries the folder itself.
            next_layer_branch(f, "feat/example-api", "feat/example", True)

    for outage, key in outages:
        for api_branch in ("fresh from default, ref only", "from feat/example, worktree"):
            for label, interrupt in (("unfinished feat-example sync journal", unfinished_journal),
                                     ("feat/example worktree MERGE_HEAD", change_merge_in_progress)):
                @test("Q1: " + label + " reports sync interrupted for declared layer branch "
                      + "feat/example-api (" + api_branch + ") with " + outage + " unavailable")
                def layer_branch_interrupted(f, key=key, api_branch=api_branch, interrupt=interrupt):
                    declared_api_layer(f, api_branch)
                    interrupt(f)
                    f.state[key] = True
                    f.inspect(script, ["feat/example-api"], error="sync interrupted")

    # A stale invoking-checkout tasks.md cannot declare a layer that the
    # change branch's own snapshot no longer declares.
    def undeclared_api_merge(f, first):
        if first == "worktree":
            first_tree = f.temp / "first-worktree"
            f.git("worktree", "add", "-q", "-b", "feat/example", str(first_tree), "main")
            f.folder(layers=("core",), issues="core: 11\n", contracts=f.contract("core"),
                     root=first_tree)
            f.write("example.py", "fixture = True\n", root=first_tree)
            f.head = f.commit("core implementation without api layer", first_tree)
            f.tree("feat/example", first_tree)
        else:
            f.branch("feat/example")
            f.folder(layers=("core",), issues="core: 11\n", contracts=f.contract("core"))
            f.write("example.py", "fixture = True\n")
            f.head = f.commit("core implementation without api layer")
            f.git("checkout", "-q", "main")
            f.state["branch"] = "main"
        api_tree = f.temp / "api-worktree"
        f.git("worktree", "add", "-q", "-b", "feat/example-api", str(api_tree), "main")
        f.tree("feat/example-api", api_tree)
        (git_dir(f, api_tree) / "MERGE_HEAD").write_text(f.base + "\n")

    def stale_checkout_tasks(f):
        f.write("openspec/changes/feat-example/tasks.md",
                "# Tasks\n\n## :core\n- [ ] Implement\n\n## :api\n- [ ] Implement\n")

    for first in ("worktree", "ref only"):
        for target in ("feat-example", "feat/example"):
            @test("Q2: stale checkout tasks.md declaring :api does not make feat/example-api MERGE_HEAD "
                  + "interrupt " + target + " (feat/example " + first + "), GitHub available")
            def stale_declaration_routes(f, first=first, target=target):
                undeclared_api_merge(f, first)
                expected = f.inspect(script, [target], CLASSIFY)
                stale_checkout_tasks(f)
                routed = f.inspect(script, [target], CLASSIFY)
                assert routed == expected, "stale checkout declaration changed the route"

            for outage, key in outages:
                @test("Q2: stale checkout tasks.md declaring :api does not make feat/example-api MERGE_HEAD "
                      + "interrupt " + target + " (feat/example " + first + "), " + outage + " unavailable")
                def stale_declaration_offline(f, first=first, target=target, key=key):
                    undeclared_api_merge(f, first)
                    stale_checkout_tasks(f)
                    f.state[key] = True
                    f.inspect(script, [target], error="unavailable", absent="sync interrupted")

    # A legacy fix branch that verifiably owns feat-example names that change
    # before any GitHub read: the local origin/HEAD supplies the default ref
    # its ownership is checked against when the repository view is down.
    def legacy_fix_owner(f):
        fix_tree = f.temp / "fix-worktree"
        f.git("worktree", "add", "-q", "-b", "fix/example", str(fix_tree), "main")
        f.folder(playbook=None, layers=("core",), issues="core: 11\n",
                 contracts=f.contract("core"), root=fix_tree)
        f.write("example.py", "fixture = True\n", root=fix_tree)
        f.head = f.commit("legacy fix implementation", fix_tree)
        f.tree("fix/example", fix_tree)
        return fix_tree

    def local_origin_head(f):
        f.git("symbolic-ref", "refs/remotes/origin/HEAD", "refs/remotes/origin/main")

    def legacy_journal(f, fix_tree):
        unfinished_journal(f)

    def legacy_merge_in_progress(f, fix_tree):
        (git_dir(f, fix_tree) / "MERGE_HEAD").write_text(f.base + "\n")

    for label, interrupt in (("unfinished feat-example sync journal", legacy_journal),
                             ("fix/example worktree MERGE_HEAD", legacy_merge_in_progress)):
        @test("T1: " + label + " reports sync interrupted for legacy fix/example owning feat-example, "
              + "fix/example and feat-example input, local origin/HEAD, gh repo view unavailable")
        def legacy_owner_interrupted(f, interrupt=interrupt):
            fix_tree = legacy_fix_owner(f)
            local_origin_head(f)
            interrupt(f, fix_tree)
            f.state["repo_unavailable"] = True
            for target in ("fix/example", "feat-example"):
                f.inspect(script, [target], error="sync interrupted")

    # A stale invoking-checkout copy of the legacy-owned folder cannot declare
    # a layer the owning fix branch no longer declares, online or offline.
    def legacy_owner_with_unrelated_api_merge(f, origin_head):
        legacy_fix_owner(f)
        api_tree = f.temp / "api-worktree"
        f.git("worktree", "add", "-q", "-b", "feat/example-api", str(api_tree), "main")
        f.tree("feat/example-api", api_tree)
        (git_dir(f, api_tree) / "MERGE_HEAD").write_text(f.base + "\n")
        if origin_head:
            local_origin_head(f)

    def stale_checkout_legacy_folder(f):
        # Uncommitted in the invoking main checkout; verifiable as a folder.
        f.folder(playbook=None, layers=("core", "api"), issues="core: 11\napi: 12\n",
                 contracts=f.contract("core"))

    for origin_head in (True, False):
        head_label = "with" if origin_head else "without"

        @test("T2: stale checkout feat-example declaring :api does not make feat/example-api MERGE_HEAD "
              + "interrupt legacy fix/example owner, " + head_label + " origin/HEAD, GitHub available")
        def legacy_stale_routes(f, origin_head=origin_head):
            legacy_owner_with_unrelated_api_merge(f, origin_head)
            expected = f.inspect(script, ["feat-example"], CLASSIFY, "bug-fix")
            stale_checkout_legacy_folder(f)
            routed = f.inspect(script, ["feat-example"], CLASSIFY, "bug-fix")
            assert routed == expected, "stale checkout declaration changed the route"

        @test("T2: stale checkout feat-example declaring :api does not make feat/example-api MERGE_HEAD "
              + "interrupt legacy fix/example owner, " + head_label + " origin/HEAD, gh repo view unavailable")
        def legacy_stale_offline(f, origin_head=origin_head):
            legacy_owner_with_unrelated_api_merge(f, origin_head)
            stale_checkout_legacy_folder(f)
            f.state["repo_unavailable"] = True
            f.inspect(script, ["feat-example"], error="unavailable", absent="sync interrupted")

    # A stale local origin/HEAD is only provisional: when GitHub names a
    # different default, the GitHub-free pre-check must not decide the result.
    def stale_origin_head_declaring_api(f, api_worktree):
        f.git("checkout", "-q", "-b", "old-default")
        f.folder(layers=("core", "api"), issues="core: 11\napi: 12\n", contracts=f.contract("core"))
        old = f.commit("old default declaring the api layer")
        f.git("checkout", "-q", "main")
        f.git("branch", "-q", "-D", "old-default")
        f.git("update-ref", "refs/remotes/origin/old", old)
        f.git("symbolic-ref", "refs/remotes/origin/HEAD", "refs/remotes/origin/old")
        if api_worktree:
            api_tree = f.temp / "api-worktree"
            f.git("worktree", "add", "-q", "-b", "feat/example-api", str(api_tree), "main")
            f.tree("feat/example-api", api_tree)
        else:
            f.git("branch", "-q", "feat/example-api", "main")
        f.head = f.base

    for api_worktree in (True, False):
        api_label = "worktree" if api_worktree else "ref only"

        @test("S3: stale local origin/HEAD (origin/old) declaring :api does not make feat-example's journal "
              + "interrupt feat/example-api (" + api_label + ") when GitHub names main")
        def stale_origin_head_routes(f, api_worktree=api_worktree):
            stale_origin_head_declaring_api(f, api_worktree)
            control = f.outcome(script, ["feat/example-api"])
            unfinished_journal(f)
            result = f.outcome(script, ["feat/example-api"])
            output = result.stdout + result.stderr
            assert "sync interrupted" not in output.lower(), (
                "provisional origin/HEAD decided the result; got " + output.strip())
            assert (result.returncode, result.stdout) == (control.returncode, control.stdout), (
                "journal changed the authoritative result; control " + repr(control.stdout + control.stderr)
                + ", got " + repr(output))

        @test("S3: stale local origin/HEAD (origin/old) declaring :api lets feat-example's journal interrupt "
              + "feat/example-api (" + api_label + ") with gh repo view unavailable")
        def stale_origin_head_offline(f, api_worktree=api_worktree):
            stale_origin_head_declaring_api(f, api_worktree)
            unfinished_journal(f)
            f.state["repo_unavailable"] = True
            f.inspect(script, ["feat/example-api"], error="sync interrupted")

    # Exact change markers need no default-branch ownership inference. A stale
    # origin/HEAD and missing authoritative remote ref must not hide them.
    for target in ("feat-example", "feat/example"):
        for label, interrupt in (("unfinished feat-example sync journal", unfinished_journal),
                                 ("feat/example worktree MERGE_HEAD", change_merge_in_progress)):
            @test("U1: " + label + " reports sync interrupted for " + target
                  + " with stale origin/HEAD, healthy GitHub main and missing origin/main")
            def exact_interrupt_without_default(f, target=target, interrupt=interrupt):
                f.implementation()
                f.pr()
                f.git("update-ref", "refs/remotes/origin/old", f.base)
                f.git("symbolic-ref", "refs/remotes/origin/HEAD", "refs/remotes/origin/old")
                f.git("update-ref", "-d", "refs/remotes/origin/main")
                # Control: without an exact marker, unavailable evidence must
                # still stop without inventing a lifecycle step.
                f.inspect(script, [target], error="unavailable", absent="sync interrupted")
                interrupt(f)
                f.inspect(script, [target], error="sync interrupted")

    # PR input names its change through the PR's head branch. Once GitHub
    # resolves that head, the head's exact markers stop the run the same way,
    # even when the default's remote ref is missing locally.
    for target in ("23", "https://github.com/owner/repo/pull/23"):
        for label, interrupt in (("unfinished feat-example sync journal", unfinished_journal),
                                 ("feat/example worktree MERGE_HEAD", change_merge_in_progress)):
            @test("V1: " + label + " reports sync interrupted for PR input " + target
                  + " (open PR, head feat/example) with stale origin/HEAD, healthy GitHub main and missing origin/main")
            def pr_exact_interrupt_without_default(f, target=target, interrupt=interrupt):
                f.implementation()
                f.pr()
                f.git("update-ref", "refs/remotes/origin/old", f.base)
                f.git("symbolic-ref", "refs/remotes/origin/HEAD", "refs/remotes/origin/old")
                f.git("update-ref", "-d", "refs/remotes/origin/main")
                # Control: without an exact marker, unavailable evidence must
                # still stop without inventing a lifecycle step.
                f.inspect(script, [target], error="unavailable", absent="sync interrupted")
                interrupt(f)
                f.inspect(script, [target], error="sync interrupted")

    # PR input whose verified head names a change with an unverified declared
    # layer branch: the head's exact markers stop the run before any PR list
    # read (head_ref of the missing layer branch), even when only `gh pr list`
    # is down while `gh pr view` still resolves the PR.
    def pr_head_declaring_missing_layer(f):
        f.implementation(layers=("core", "api"), issues="core: 11\napi: 12\n",
                         contracts=f.contract("core"))
        f.pr()
        f.state["pr_list_unavailable"] = True

    for target in ("23", "https://github.com/owner/repo/pull/23"):
        for label, interrupt in (("unfinished feat-example sync journal", unfinished_journal),
                                 ("feat/example worktree MERGE_HEAD", change_merge_in_progress)):
            @test("W2: " + label + " reports sync interrupted for PR input " + target
                  + " (open PR, head feat/example declaring :core and :api, no feat/example-api branch)"
                  + " with gh pr view available and gh pr list unavailable")
            def pr_interrupt_before_pr_list(f, target=target, interrupt=interrupt):
                pr_head_declaring_missing_layer(f)
                interrupt(f)
                f.inspect(script, [target], error="sync interrupted")

        @test("W2: no interrupted sync for PR input " + target + " (head feat/example declaring :core and :api)"
              + " with gh pr list unavailable still fails unavailable")
        def pr_list_unavailable_without_interrupt(f, target=target):
            pr_head_declaring_missing_layer(f)
            f.inspect(script, [target], error="unavailable", absent="sync interrupted")

    # PR input whose verified head is a declared layer branch without a folder
    # of its own: only origin/main's feat-example declares :core and :api, and
    # feat/example has no local ref. The change the head names is checked for
    # an interrupted sync before the PR list read that feat/example's missing
    # ref would need.
    def pr_head_undeclaring_layer_branch(f):
        f.git("checkout", "-q", "-b", "default-tip")
        f.folder(layers=("core", "api"), issues="core: 11\napi: 12\n", contracts=f.contract("core"))
        default_tip = f.commit("default declares the core and api layers")
        f.git("checkout", "-q", "main")
        f.git("branch", "-q", "-D", "default-tip")
        f.git("update-ref", "refs/remotes/origin/main", default_tip)
        # feat/example-api forks from before the folder existed: no folder of its own.
        f.branch("feat/example-api")
        f.write("api.py", "fixture = True\n")
        f.head = f.commit("api implementation")
        f.git("checkout", "-q", "main")
        f.state["branch"] = "main"
        f.pr(branch="feat/example-api")

    for target in ("23", "https://github.com/owner/repo/pull/23"):
        @test("W3: unfinished feat-example sync journal reports sync interrupted for PR input " + target
              + " (open PR, head feat/example-api without its own folder, origin/main feat-example declaring"
              + " :core and :api, no feat/example ref) with gh pr view available and gh pr list unavailable")
        def pr_layer_head_interrupt_before_pr_list(f, target=target):
            pr_head_undeclaring_layer_branch(f)
            unfinished_journal(f)
            f.state["pr_list_unavailable"] = True
            f.inspect(script, [target], error="sync interrupted")

        @test("W3: no interrupted sync for PR input " + target + " (head feat/example-api without its own"
              + " folder, no feat/example ref) with gh pr list unavailable still fails unavailable")
        def pr_layer_head_unavailable_without_interrupt(f, target=target):
            pr_head_undeclaring_layer_branch(f)
            f.state["pr_list_unavailable"] = True
            f.inspect(script, [target], error="unavailable", absent="sync interrupted")

        @test("W3: unfinished feat-example sync journal reports sync interrupted for PR input " + target
              + " (head feat/example-api without its own folder, no feat/example ref) with gh pr list available")
        def pr_layer_head_interrupt_pr_list_healthy(f, target=target):
            pr_head_undeclaring_layer_branch(f)
            unfinished_journal(f)
            f.inspect(script, [target], error="sync interrupted")

    # PR input whose verified head exists only as refs/remotes/origin/<head>:
    # that snapshot alone declares feat/example-api as feat-example's :api
    # layer. When it matches the SHA gh pr view returned, the local pre-check
    # reads it before the PR list read that would otherwise mask the journal.
    def pr_remote_only_layer_head(f, remote):
        f.branch("feat/example-api")
        f.folder(layers=("core", "api"), issues="core: 11\napi: 12\n", contracts=f.contract("core"))
        f.write("api.py", "fixture = True\n")
        f.head = f.commit("api layer declares the change")
        f.git("checkout", "-q", "main")
        f.state["branch"] = "main"
        f.pr(branch="feat/example-api")
        tracked = f.head
        if remote == "stale":
            tracked = f.git("rev-parse", "feat/example-api~1")
        f.git("update-ref", "refs/remotes/origin/feat/example-api", tracked)
        f.git("update-ref", "-d", "refs/heads/feat/example-api")
        f.state["pr_list_unavailable"] = True

    for target in ("23", "https://github.com/owner/repo/pull/23"):
        @test("X1: unfinished feat-example sync journal reports sync interrupted for PR input " + target
              + " whose head is only a remote-tracking ref matching the verified PR head, with gh pr list"
              + " unavailable")
        def pr_remote_snapshot_interrupt(f, target=target):
            pr_remote_only_layer_head(f, "match")
            unfinished_journal(f)
            f.inspect(script, [target], error="sync interrupted")

        @test("X1: a stale remote-tracking PR head is not read for PR input " + target
              + " (journal present, gh pr list unavailable): fails unavailable")
        def pr_stale_remote_snapshot_unavailable(f, target=target):
            pr_remote_only_layer_head(f, "stale")
            unfinished_journal(f)
            f.inspect(script, [target], error="unavailable", absent="sync interrupted")

    # A team re-invocation with no recoverable change state: no verified folder,
    # no change branch or worktree, and GitHub answers with no PR for it.
    for target in ("feat-example", "feat/example"):
        @test("M1: re-evaluation without any change state reports missing change state for "
              + target + " input")
        def reevaluate_nothing(f, target=target):
            f.inspect(script, [target, "--reevaluate-head", f.base], error="missing change state")

        @test("M1: re-evaluation without change state and GitHub unavailable still fails unavailable for "
              + target + " input")
        def reevaluate_nothing_offline(f, target=target):
            f.state["gh_unavailable"] = True
            f.inspect(script, [target, "--reevaluate-head", f.base], error="unavailable",
                      absent="missing change state")

        @test("M1: re-evaluation with change state but another head still reports head mismatch for "
              + target + " input")
        def reevaluate_other_head(f, target=target):
            f.implementation()
            f.inspect(script, [target, "--reevaluate-head", f.base], error="head mismatch",
                      absent="missing change state")

    @test("M1: sync of a PR GitHub reports not found without change state reports missing change state")
    def sync_nothing(f):
        f.inspect(script, ["feat-example", "--sync-pr", "23", "--expected-head", f.base,
                           "--default-sha", f.base], error="missing change state")

    @test("M1: sync without change state and GitHub unavailable still fails unavailable")
    def sync_nothing_offline(f):
        f.state["gh_unavailable"] = True
        f.inspect(script, ["feat-example", "--sync-pr", "23", "--expected-head", f.base,
                           "--default-sha", f.base], error="unavailable", absent="missing change state")

    def attempt(case):
        try:
            with tempfile.TemporaryDirectory(prefix="dev-state-real-") as temp:
                case[1](Fixture(temp))
        except (AssertionError, OSError, subprocess.TimeoutExpired) as exc:
            return str(exc).replace("\n", " | ")
        return None

    # Every case has its own repository, so they can run side by side.
    with ThreadPoolExecutor(max_workers=min(8, os.cpu_count() or 1)) as pool:
        outcomes = list(pool.map(attempt, tests))
    failed = 0
    for (name, _), problem in zip(tests, outcomes):
        failed += problem is not None
        print("ok   " + name if problem is None else "FAIL " + name + ": " + problem)
    print("\n" + str(len(tests) - failed) + " passed, " + str(failed) + " failed (real git)")
    return bool(failed)


if __name__ == "__main__":
    sys.exit(main(Path(sys.argv[1]).resolve()))
