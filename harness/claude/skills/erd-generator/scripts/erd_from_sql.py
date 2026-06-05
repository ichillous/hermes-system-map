#!/usr/bin/env python3
"""
erd_from_sql.py — Generate an ERD (Mermaid + DBML) from PostgreSQL DDL.

Parses one or more .sql files (CREATE TABLE statements, inline constraints,
and separate ALTER TABLE ... ADD CONSTRAINT statements) and emits:
  - a Mermaid `erDiagram` (default, to stdout)
  - DBML (with --dbml)

Designed for Postgres dumps (e.g. Supabase `supabase db dump`), so it is
robust to:
  - quoted identifiers:  "public"."enrollments", "id", "uuid"
  - schema-qualified names: public.foo / "public"."foo"
  - CREATE TABLE IF NOT EXISTS
  - SQL comments: -- line and /* block */
  - inline PRIMARY KEY / REFERENCES on a column
  - table-level CONSTRAINT ... PRIMARY KEY (...) / FOREIGN KEY (...) REFERENCES
  - separate `ALTER TABLE ONLY x ADD CONSTRAINT ... FOREIGN KEY ...` (multi-line)

Usage:
    python erd_from_sql.py <schema.sql> [more.sql ...]          # Mermaid -> stdout
    python erd_from_sql.py <schema.sql> --dbml                  # DBML  -> stdout
    python erd_from_sql.py <schema.sql> -o docs/data-model/erd.md
    python erd_from_sql.py <schema.sql> --dbml -o docs/data-model/erd.dbml

No third-party dependencies — standard library only.
"""

from __future__ import annotations

import argparse
import re
import sys
from dataclasses import dataclass, field
from typing import Optional


# ──────────────────────────────────────────────────────────────────────────────
# Data model
# ──────────────────────────────────────────────────────────────────────────────
@dataclass
class Column:
    name: str
    type: str
    pk: bool = False
    fk: bool = False
    not_null: bool = False


@dataclass
class Relationship:
    from_table: str
    from_col: str
    to_table: str
    to_col: str


@dataclass
class Table:
    name: str
    columns: list[Column] = field(default_factory=list)

    def col(self, name: str) -> Optional[Column]:
        for c in self.columns:
            if c.name == name:
                return c
        return None


# ──────────────────────────────────────────────────────────────────────────────
# Cleaning / tokenizing helpers
# ──────────────────────────────────────────────────────────────────────────────
def strip_comments(sql: str) -> str:
    """Remove -- line comments and /* */ block comments (not inside strings)."""
    # Block comments first.
    sql = re.sub(r"/\*.*?\*/", "", sql, flags=re.DOTALL)
    out_lines = []
    for line in sql.splitlines():
        # Drop a -- comment, but be conservative about '--' inside quotes.
        in_s = in_d = False
        cut = None
        i = 0
        while i < len(line):
            ch = line[i]
            if ch == "'" and not in_d:
                in_s = not in_s
            elif ch == '"' and not in_s:
                in_d = not in_d
            elif ch == "-" and i + 1 < len(line) and line[i + 1] == "-" and not in_s and not in_d:
                cut = i
                break
            i += 1
        out_lines.append(line if cut is None else line[:cut])
    return "\n".join(out_lines)


def unquote(ident: str) -> str:
    """Strip surrounding double quotes and any schema prefix -> bare name."""
    ident = ident.strip()
    # Take the last dotted segment: "public"."enrollments" -> "enrollments"
    parts = re.findall(r'"[^"]+"|[A-Za-z_][\w$]*', ident)
    if parts:
        ident = parts[-1]
    return ident.strip().strip('"')


def split_top_level(body: str) -> list[str]:
    """Split a CREATE TABLE body on top-level commas (ignoring nested parens)."""
    items, depth, cur = [], 0, []
    in_s = in_d = False
    for ch in body:
        if ch == "'" and not in_d:
            in_s = not in_s
        elif ch == '"' and not in_s:
            in_d = not in_d
        if not in_s and not in_d:
            if ch == "(":
                depth += 1
            elif ch == ")":
                depth -= 1
            elif ch == "," and depth == 0:
                items.append("".join(cur))
                cur = []
                continue
        cur.append(ch)
    if cur:
        items.append("".join(cur))
    return [i.strip() for i in items if i.strip()]


def normalize_type(t: str) -> str:
    """Clean a column type: drop quotes around each token, keep multi-word types.

    e.g.  "timestamp with time zone"   -> timestamp with time zone
          "public"."enrollment_status" -> enrollment_status
          "uuid"                        -> uuid
    """
    t = t.strip()
    if not t:
        return "unknown"
    # Schema-qualified custom type: "public"."foo" -> foo
    if "." in t and re.fullmatch(QUALIFIED, t.strip()):
        return unquote(t)
    # Otherwise strip quotes from each whitespace-separated token.
    tokens = [tok.strip().strip('"') for tok in t.split()]
    return " ".join(tok for tok in tokens if tok) or "unknown"


def parse_paren_columns(text: str) -> list[str]:
    """Parse a `(col1, col2)` list into bare column names."""
    inner = text[text.find("(") + 1 : text.rfind(")")]
    return [unquote(c) for c in split_top_level(inner) if c.strip()]


# A column type is everything up to the first top-level constraint keyword.
TYPE_STOP = re.compile(
    r"\b(PRIMARY\s+KEY|REFERENCES|NOT\s+NULL|NULL|DEFAULT|UNIQUE|CHECK|GENERATED|COLLATE)\b",
    re.IGNORECASE,
)
IDENT = r'(?:"[^"]+"|[A-Za-z_][\w$]*)'
QUALIFIED = rf'(?:{IDENT}\.)*{IDENT}'


# ──────────────────────────────────────────────────────────────────────────────
# Statement-level parsing
# ──────────────────────────────────────────────────────────────────────────────
def iter_statements(sql: str):
    """Yield raw statements split on top-level semicolons."""
    depth, cur, in_s, in_d = 0, [], False, False
    for ch in sql:
        if ch == "'" and not in_d:
            in_s = not in_s
        elif ch == '"' and not in_s:
            in_d = not in_d
        if not in_s and not in_d:
            if ch == "(":
                depth += 1
            elif ch == ")":
                depth -= 1
            elif ch == ";" and depth == 0:
                yield "".join(cur)
                cur = []
                continue
        cur.append(ch)
    if "".join(cur).strip():
        yield "".join(cur)


CREATE_RE = re.compile(
    rf'CREATE\s+TABLE\s+(?:IF\s+NOT\s+EXISTS\s+)?({QUALIFIED})\s*\((.*)\)',
    re.IGNORECASE | re.DOTALL,
)
ALTER_FK_RE = re.compile(
    rf'ALTER\s+TABLE\s+(?:ONLY\s+)?({QUALIFIED}).*?'
    rf'FOREIGN\s+KEY\s*\(([^)]*)\)\s*REFERENCES\s+({QUALIFIED})\s*\(([^)]*)\)',
    re.IGNORECASE | re.DOTALL,
)
ALTER_PK_RE = re.compile(
    rf'ALTER\s+TABLE\s+(?:ONLY\s+)?({QUALIFIED}).*?'
    rf'PRIMARY\s+KEY\s*\(([^)]*)\)',
    re.IGNORECASE | re.DOTALL,
)


def parse_create_table(stmt: str, tables: dict, rels: list):
    m = CREATE_RE.search(stmt)
    if not m:
        return
    tname = unquote(m.group(1))
    body = m.group(2)
    table = tables.setdefault(tname, Table(tname))

    for item in split_top_level(body):
        upper = item.upper().lstrip()
        # Table-level constraints
        if upper.startswith(("CONSTRAINT", "PRIMARY KEY", "FOREIGN KEY", "UNIQUE", "CHECK")):
            if re.search(r"\bPRIMARY\s+KEY\b", item, re.IGNORECASE):
                for cn in parse_paren_columns(item):
                    c = table.col(cn)
                    if c:
                        c.pk = True
            fk = re.search(
                rf"FOREIGN\s+KEY\s*\(([^)]*)\)\s*REFERENCES\s+({QUALIFIED})\s*\(([^)]*)\)",
                item,
                re.IGNORECASE,
            )
            if fk:
                src_cols = parse_paren_columns("(" + fk.group(1) + ")")
                ref_table = unquote(fk.group(2))
                ref_cols = parse_paren_columns("(" + fk.group(3) + ")")
                for sc, rc in zip(src_cols, ref_cols):
                    if (c := table.col(sc)):
                        c.fk = True
                    rels.append(Relationship(tname, sc, ref_table, rc))
            continue

        # Regular column: first token is the name.
        nm = re.match(rf"\s*({IDENT})", item)
        if not nm:
            continue
        col_name = unquote(nm.group(1))
        rest = item[nm.end():].strip()
        stop = TYPE_STOP.search(rest)
        col_type = (rest[: stop.start()] if stop else rest).strip()
        col_type = normalize_type(col_type)
        col = Column(
            name=col_name,
            type=col_type or "unknown",
            pk=bool(re.search(r"\bPRIMARY\s+KEY\b", rest, re.IGNORECASE)),
            not_null=bool(re.search(r"\bNOT\s+NULL\b", rest, re.IGNORECASE)),
        )
        # Inline REFERENCES
        ref = re.search(rf"REFERENCES\s+({QUALIFIED})\s*(?:\(([^)]*)\))?", rest, re.IGNORECASE)
        if ref:
            col.fk = True
            ref_table = unquote(ref.group(1))
            ref_col = parse_paren_columns("(" + ref.group(2) + ")")[0] if ref.group(2) else "id"
            rels.append(Relationship(tname, col_name, ref_table, ref_col))
        table.columns.append(col)


def parse_alter(stmt: str, tables: dict, rels: list):
    fk = ALTER_FK_RE.search(stmt)
    if fk:
        tname = unquote(fk.group(1))
        src_cols = parse_paren_columns("(" + fk.group(2) + ")")
        ref_table = unquote(fk.group(3))
        ref_cols = parse_paren_columns("(" + fk.group(4) + ")")
        table = tables.setdefault(tname, Table(tname))
        for sc, rc in zip(src_cols, ref_cols):
            if (c := table.col(sc)):
                c.fk = True
            rels.append(Relationship(tname, sc, ref_table, rc))
        return
    pk = ALTER_PK_RE.search(stmt)
    if pk and "FOREIGN KEY" not in stmt.upper():
        tname = unquote(pk.group(1))
        table = tables.setdefault(tname, Table(tname))
        for cn in parse_paren_columns("(" + pk.group(2) + ")"):
            if (c := table.col(cn)):
                c.pk = True


def parse_sql(sql: str) -> tuple[dict, list]:
    sql = strip_comments(sql)
    tables: dict[str, Table] = {}
    rels: list[Relationship] = []
    statements = list(iter_statements(sql))
    # Pass 1: CREATE TABLE (so columns exist before ALTERs flag them).
    for stmt in statements:
        if re.search(r"\bCREATE\s+TABLE\b", stmt, re.IGNORECASE):
            parse_create_table(stmt, tables, rels)
    # Pass 2: ALTER TABLE constraints.
    for stmt in statements:
        if re.search(r"\bALTER\s+TABLE\b", stmt, re.IGNORECASE):
            parse_alter(stmt, tables, rels)
    # Dedup relationships.
    seen, uniq = set(), []
    for r in rels:
        key = (r.from_table, r.from_col, r.to_table, r.to_col)
        if key not in seen:
            seen.add(key)
            uniq.append(r)
    return tables, uniq


# ──────────────────────────────────────────────────────────────────────────────
# Emitters
# ──────────────────────────────────────────────────────────────────────────────
def _mermaid_type(t: str) -> str:
    # Mermaid attribute types must be a single token.
    return re.sub(r"[^\w]", "_", t.strip()) or "unknown"


def emit_mermaid(tables: dict, rels: list) -> str:
    lines = ["```mermaid", "erDiagram"]
    for t in tables.values():
        lines.append(f"    {t.name} {{")
        for c in t.columns:
            keys = []
            if c.pk:
                keys.append("PK")
            if c.fk:
                keys.append("FK")
            suffix = f' "{",".join(keys)}"' if keys else ""
            lines.append(f"        {_mermaid_type(c.type)} {c.name}{suffix}")
        if not t.columns:
            lines.append("        unknown id")
        lines.append("    }")
    for r in rels:
        # Child (has FK) many-to-one parent. ||--o{ = one-to-many.
        if r.to_table in tables and r.from_table in tables:
            child_col = tables[r.from_table].col(r.from_col)
            optional = child_col is not None and not child_col.not_null
            conn = "||--o{" if optional else "||--|{"
            label = r.from_col
            lines.append(f'    {r.to_table} {conn} {r.from_table} : "{label}"')
    lines.append("```")
    return "\n".join(lines)


def emit_dbml(tables: dict, rels: list) -> str:
    lines = []
    for t in tables.values():
        lines.append(f"Table {t.name} {{")
        for c in t.columns:
            settings = []
            if c.pk:
                settings.append("pk")
            if c.not_null and not c.pk:
                settings.append("not null")
            s = f" [{', '.join(settings)}]" if settings else ""
            lines.append(f'  {c.name} "{c.type}"{s}')
        lines.append("}")
        lines.append("")
    for r in rels:
        if r.to_table in tables and r.from_table in tables:
            lines.append(
                f"Ref: {r.from_table}.{r.from_col} > {r.to_table}.{r.to_col}"
            )
    return "\n".join(lines)


# ──────────────────────────────────────────────────────────────────────────────
# CLI
# ──────────────────────────────────────────────────────────────────────────────
def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description="Generate an ERD (Mermaid/DBML) from Postgres DDL.")
    ap.add_argument("sql", nargs="+", help="One or more .sql files to parse.")
    ap.add_argument("--dbml", action="store_true", help="Emit DBML instead of Mermaid.")
    ap.add_argument("-o", "--out", help="Write output to this file instead of stdout.")
    args = ap.parse_args(argv)

    combined = ""
    for path in args.sql:
        try:
            with open(path, "r", encoding="utf-8") as f:
                combined += "\n" + f.read()
        except OSError as e:
            print(f"error: cannot read {path}: {e}", file=sys.stderr)
            return 2

    tables, rels = parse_sql(combined)
    if not tables:
        print("warning: no CREATE TABLE statements found", file=sys.stderr)

    output = emit_dbml(tables, rels) if args.dbml else emit_mermaid(tables, rels)

    if args.out:
        with open(args.out, "w", encoding="utf-8") as f:
            f.write(output + "\n")
        print(
            f"wrote {args.out}  ({len(tables)} tables, {len(rels)} relationships)",
            file=sys.stderr,
        )
    else:
        print(output)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
