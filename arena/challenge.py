"""Data-only shareable challenge files: validated without running code.

    python3 -m arena.challenge validate challenges/first_crossing.json
    python3 -m arena.challenge info

Shared challenge files carry only public match rules (map, versions, objective,
purse, roles, seed policy). Tokens, credentials, local paths, URLs and runnable
code are rejected on load.
"""
import argparse
import json
import re
import sys
from pathlib import Path

from .fightroom import (
    CREDITS,
    KINDS,
    SIDES,
    WORKS,
    FightRoom,
)
from .journal import RULES_VERSION, content_version
from .warroom import _finite_num

SCHEMA = "towers-challenge/v1"
MAX_BYTES = 65536

VALID_MAPS = ("meadow", "ridge", "ford", "wood", "village", "bridge", "hillfort", "sunken_road", "keep")
VALID_SIZES = ("small", "medium", "large")
VALID_OBJECTIVES = ("pitch", "siege", "same_army")
VALID_ROLES = ("any", "computer", "human", "agent", "scripted")
SEED_POLICIES = ("fixed", "random", "paired_swap")
VALID_TERMS = ("tent", "quarter", "exchange")
VALID_OBSERVATIONS = ("filtered", "open_reveal")

ID_RE = re.compile(r"^[a-z0-9][a-z0-9_.-]{0,63}$")
VER_RE = re.compile(r"^[a-z0-9][a-z0-9_./:-]{0,63}$")

ALLOWED_KEYS = frozenset((
    "schema",
    "id",
    "title",
    "description",
    "map",
    "size",
    "rules_version",
    "content_version",
    "objective",
    "purse",
    "roles",
    "observation",
    "seed_policy",
    "seed",
    "allowed_units",
    "allowed_works",
    "deployment_only",
    "terms",
    "baseline_plans",
))

FORBIDDEN_KEYS = frozenset((
    "token", "tokens", "secret", "secrets", "password", "passwd", "api_key", "apikey",
    "auth", "authorization", "bearer", "cookie", "credential", "credentials", "env",
    "script", "scripts", "code", "exec", "eval", "cmd", "command", "commands", "shell",
    "path", "paths", "file", "files", "dir", "directory", "home", "cwd",
    "url", "urls", "uri", "webhook", "endpoint", "mcp", "import", "module", "python", "gdscript",
))

SECRET_VALUE_RE = re.compile(
    r"(?i)(?:bearer\s+[a-z0-9._~+/=-]{8,}|sk-[a-z0-9_-]{12,}|ghp_[a-z0-9]{16,}|akia[0-9a-z]{16}|xox[baprs]-[a-z0-9-]{10,})"
)
PATH_VALUE_RE = re.compile(
    r"(?:^|[\s'\"])(?:/(?:home|Users|tmp|var|etc|root|opt|proc|sys)/|[A-Za-z]:\\|~/|\.\./|file://)"
)
URL_VALUE_RE = re.compile(r"(?i)\bhttps?://")


def _reject_nonfinite(token):
    raise ValueError(f"invalid number: {token}")


def _check_safe_text(value, field, limit=240):
    if not isinstance(value, str):
        raise ValueError(f"{field} must be a string")
    if any(ord(c) < 32 or ord(c) == 127 for c in value):
        raise ValueError(f"{field} must not contain control characters")
    cleaned = value.strip()
    if len(cleaned) > limit:
        raise ValueError(f"{field} must be at most {limit} characters")
    if SECRET_VALUE_RE.search(cleaned):
        raise ValueError(f"{field} looks like it contains a secret or token")
    if PATH_VALUE_RE.search(cleaned):
        raise ValueError(f"{field} must not contain local filesystem paths")
    if URL_VALUE_RE.search(cleaned):
        raise ValueError(f"{field} must not contain URLs")
    return cleaned


def _scan_forbidden(obj, where="root"):
    """Recursively reject forbidden keys, local paths, tokens, URLs and control chars."""
    if isinstance(obj, dict):
        for k, v in obj.items():
            if not isinstance(k, str):
                raise ValueError(f"{where}: object keys must be strings")
            kl = k.lower().strip()
            if kl in FORBIDDEN_KEYS:
                raise ValueError(f"{where}.{k}: forbidden field in shared challenge file")
            _scan_forbidden(v, f"{where}.{k}")
    elif isinstance(obj, list):
        for idx, item in enumerate(obj):
            _scan_forbidden(item, f"{where}[{idx}]")
    elif isinstance(obj, str):
        if any(ord(c) < 32 or ord(c) == 127 for c in obj):
            raise ValueError(f"{where}: string contains control characters")
        if SECRET_VALUE_RE.search(obj):
            raise ValueError(f"{where}: value looks like a secret or token")
        if PATH_VALUE_RE.search(obj):
            raise ValueError(f"{where}: value must not contain local paths")
        if URL_VALUE_RE.search(obj):
            raise ValueError(f"{where}: value must not contain URLs")
    elif isinstance(obj, float) and not _finite_num(obj):
        raise ValueError(f"{where}: non-finite number")
    elif obj is not None and not isinstance(obj, (bool, int, float)):
        raise ValueError(f"{where}: unsupported value type")


def validate_challenge(data):
    """Validate a parsed challenge dict strictly as data, returning a normalized copy."""
    if not isinstance(data, dict):
        raise ValueError("challenge must be a JSON object")
    unknown = set(data) - ALLOWED_KEYS
    if unknown:
        raise ValueError(f"unknown challenge fields: {sorted(unknown)}")
    _scan_forbidden(data)

    schema = data.get("schema")
    if schema != SCHEMA:
        raise ValueError(f"schema must be {SCHEMA!r}")

    cid = data.get("id")
    if not isinstance(cid, str) or not ID_RE.fullmatch(cid):
        raise ValueError("id must be 1-64 lower-case letters, digits, _, . or -")

    title = _check_safe_text(data.get("title", cid), "title", 80)
    if not title:
        raise ValueError("title must not be empty")
    desc = _check_safe_text(data.get("description", ""), "description", 400)

    map_name = data.get("map")
    if not isinstance(map_name, str) or map_name not in VALID_MAPS:
        raise ValueError(f"map must be one of {list(VALID_MAPS)}")

    size = data.get("size", "medium")
    if not isinstance(size, str) or size not in VALID_SIZES:
        raise ValueError(f"size must be one of {list(VALID_SIZES)}")

    rules_version = data.get("rules_version")
    if not isinstance(rules_version, str) or not VER_RE.fullmatch(rules_version):
        raise ValueError("rules_version must be a valid version tag")

    cver = data.get("content_version")
    if not isinstance(cver, str) or not VER_RE.fullmatch(cver):
        raise ValueError("content_version must be a valid version tag")

    objective = data.get("objective", "siege" if map_name == "keep" else "pitch")
    if not isinstance(objective, str) or objective not in VALID_OBJECTIVES:
        raise ValueError(f"objective must be one of {list(VALID_OBJECTIVES)}")
    if objective == "siege" and map_name != "keep":
        raise ValueError("siege objective requires map='keep'")

    purse = data.get("purse", CREDITS)
    if isinstance(purse, bool) or not isinstance(purse, int) or not 200 <= purse <= 5000:
        raise ValueError("purse must be a whole number from 200 to 5000")

    seed_policy = data.get("seed_policy", "fixed")
    if not isinstance(seed_policy, str) or seed_policy not in SEED_POLICIES:
        raise ValueError(f"seed_policy must be one of {list(SEED_POLICIES)}")
    seed = data.get("seed")
    if seed_policy in ("fixed", "paired_swap"):
        if isinstance(seed, bool) or not isinstance(seed, int) or not 0 <= seed <= 2_147_483_647:
            raise ValueError(f"seed_policy={seed_policy!r} requires a non-negative integer seed")
    elif seed is not None:
        raise ValueError("seed_policy='random' must omit seed or set it to null")

    raw_roles = data.get("roles", {"red": "any", "blue": "any"})
    if not isinstance(raw_roles, dict) or set(raw_roles) - {"red", "blue", "allow_captains"}:
        raise ValueError("roles has only red, blue, allow_captains")
    roles = {}
    for side in SIDES:
        r = raw_roles.get(side, "any")
        if not isinstance(r, str) or r not in VALID_ROLES:
            raise ValueError(f"roles.{side} must be one of {list(VALID_ROLES)}")
        roles[side] = r
    allow_captains = raw_roles.get("allow_captains", False)
    if not isinstance(allow_captains, bool):
        raise ValueError("roles.allow_captains must be a boolean")
    roles["allow_captains"] = allow_captains

    observation = data.get("observation", "filtered")
    if not isinstance(observation, str) or observation not in VALID_OBSERVATIONS:
        raise ValueError(f"observation must be one of {list(VALID_OBSERVATIONS)}")

    deployment_only = data.get("deployment_only", False)
    if not isinstance(deployment_only, bool):
        raise ValueError("deployment_only must be a boolean")

    allowed_units = data.get("allowed_units")
    if allowed_units is not None:
        if not isinstance(allowed_units, list) or not allowed_units or not all(isinstance(u, str) and u in KINDS for u in allowed_units):
            raise ValueError(f"allowed_units must be a non-empty list from {sorted(KINDS)}")
        allowed_units = sorted(set(allowed_units))

    allowed_works = data.get("allowed_works")
    if allowed_works is not None:
        if not isinstance(allowed_works, list) or not all(isinstance(w, str) and w in WORKS for w in allowed_works):
            raise ValueError(f"allowed_works must be a list from {sorted(WORKS)}")
        allowed_works = sorted(set(allowed_works))

    terms = data.get("terms", list(VALID_TERMS))
    if not isinstance(terms, list) or not all(isinstance(t, str) and t in VALID_TERMS for t in terms):
        raise ValueError(f"terms must be a list from {list(VALID_TERMS)}")
    terms = [t for t in VALID_TERMS if t in terms]

    baseline = data.get("baseline_plans")
    clean_baseline = None
    if baseline is not None:
        if not isinstance(baseline, dict) or set(baseline) - set(SIDES):
            raise ValueError("baseline_plans has only red and blue")
        room = FightRoom(credits=purse, same=(objective == "same_army"))
        if objective == "siege":
            room.set_land({
                "red": {"siege": {"role": "defend"}},
                "blue": {"siege": {"role": "attack"}},
            })
        clean_baseline = {}
        for side, plan in baseline.items():
            if allowed_units is not None:
                for u in (plan.get("army") or []) if isinstance(plan, dict) else []:
                    if isinstance(u, dict) and u.get("type") not in allowed_units:
                        raise ValueError(f"baseline_plans.{side} uses disallowed unit {u.get('type')!r}")
            if allowed_works is not None:
                for w in (plan.get("works") or []) if isinstance(plan, dict) else []:
                    if isinstance(w, dict) and w.get("type") not in allowed_works:
                        raise ValueError(f"baseline_plans.{side} uses disallowed work {w.get('type')!r}")
            room.submit_plan(side, plan)
            clean_baseline[side] = room.plans[side]

    out = {
        "schema": SCHEMA,
        "id": cid,
        "title": title,
        "description": desc,
        "map": map_name,
        "size": size,
        "rules_version": rules_version,
        "content_version": cver,
        "objective": objective,
        "purse": purse,
        "roles": roles,
        "observation": observation,
        "seed_policy": seed_policy,
        "seed": seed,
        "deployment_only": deployment_only,
        "terms": terms,
    }
    if allowed_units is not None:
        out["allowed_units"] = allowed_units
    if allowed_works is not None:
        out["allowed_works"] = allowed_works
    if clean_baseline is not None:
        out["baseline_plans"] = clean_baseline
    return out


def load_challenge(path):
    """Read and validate a challenge JSON file without executing any code."""
    p = Path(path)
    raw = p.read_bytes()
    if len(raw) > MAX_BYTES:
        raise ValueError(f"challenge file exceeds {MAX_BYTES} bytes")
    data = json.loads(raw.decode("utf-8"), parse_constant=_reject_nonfinite)
    return validate_challenge(data)


def main(argv=None):
    parser = argparse.ArgumentParser(prog="python3 -m arena.challenge")
    sub = parser.add_subparsers(dest="cmd", required=True)
    v = sub.add_parser("validate", help="validate a data-only challenge JSON file")
    v.add_argument("file", type=Path)
    sub.add_parser("info", help="print current rules and content versions")
    args = parser.parse_args(argv)
    if args.cmd == "info":
        print(json.dumps({
            "schema": SCHEMA,
            "rules_version": RULES_VERSION,
            "content_version": content_version(),
        }, indent=2))
        return 0
    ch = load_challenge(args.file)
    print(f"OK {ch['id']} ({ch['map']} {ch['size']}, {ch['objective']}, purse {ch['purse']}, seed {ch['seed_policy']}:{ch['seed']}, rules {ch['rules_version']}, content {ch['content_version']})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
