#!/usr/bin/env python3
"""
Static PostgreSQL & Supabase Security Validator for ReelGatha.

Note: Runs deterministic local static checks against
supabase/migrations/202612290001_initial_schema.sql and DATABASE_SCHEMA.md
without requiring a live PostgreSQL server or Docker daemon.
"""

from __future__ import annotations

import pathlib
import re
import sys
from typing import Iterable

ROOT = pathlib.Path(__file__).resolve().parents[2]
MIGRATION_PATH = ROOT / "supabase" / "migrations" / "202612290001_initial_schema.sql"
MIGRATION_002_PATH = ROOT / "supabase" / "migrations" / "202612290002_monetization_membership_hardening.sql"
SCHEMA_DOC_PATH = ROOT / "DATABASE_SCHEMA.md"

EXPECTED_TABLES = [
    "admin_users",
    "profiles",
    "genres",
    "series",
    "episodes",
    "user_watch_history",
    "user_watchlist",
    "payment_transactions",
    "episode_unlocks",
    "series_purchases",
    "daily_ad_limits",
    "subscriptions",
    "advertisements",
    "notifications",
    "support_tickets",
]


def strip_sql_comments(sql: str) -> str:
    """Strip SQL line comments and block comments while respecting single quotes and $$ blocks."""
    out: list[str] = []
    i = 0
    n = len(sql)
    in_single = False
    in_dollar_tag: str | None = None

    while i < n:
        ch = sql[i]
        if in_dollar_tag is not None:
            if sql.startswith(in_dollar_tag, i):
                out.append(in_dollar_tag)
                i += len(in_dollar_tag)
                in_dollar_tag = None
            else:
                out.append(ch)
                i += 1
            continue

        if in_single:
            out.append(ch)
            if ch == "'" and i + 1 < n and sql[i + 1] == "'":
                out.append("'")
                i += 2
            elif ch == "'":
                in_single = False
                i += 1
            else:
                i += 1
            continue

        if sql.startswith("--", i):
            while i < n and sql[i] != "\n":
                i += 1
            continue

        if sql.startswith("/*", i):
            end = sql.find("*/", i + 2)
            if end == -1:
                raise AssertionError("Unterminated /* block comment in SQL")
            i = end + 2
            continue

        if ch == "'":
            in_single = True
            out.append(ch)
            i += 1
            continue

        if ch == "$":
            m = re.match(r"\$[A-Za-z_0-9]*\$", sql[i:])
            if m:
                in_dollar_tag = m.group(0)
                out.append(in_dollar_tag)
                i += len(in_dollar_tag)
                continue

        out.append(ch)
        i += 1

    if in_single:
        raise AssertionError("Unterminated single-quoted string literal in SQL")
    if in_dollar_tag is not None:
        raise AssertionError(f"Unterminated dollar-quoted block {in_dollar_tag} in SQL")

    return "".join(out)


def check_balanced_parentheses(sql_no_comments: str) -> None:
    """Verify parentheses are balanced outside string literals and $$ bodies."""
    depth = 0
    i = 0
    n = len(sql_no_comments)
    in_single = False
    in_dollar_tag: str | None = None

    while i < n:
        ch = sql_no_comments[i]
        if in_dollar_tag is not None:
            if sql_no_comments.startswith(in_dollar_tag, i):
                i += len(in_dollar_tag)
                in_dollar_tag = None
            else:
                i += 1
            continue
        if in_single:
            if ch == "'" and i + 1 < n and sql_no_comments[i + 1] == "'":
                i += 2
            elif ch == "'":
                in_single = False
                i += 1
            else:
                i += 1
            continue
        if ch == "'":
            in_single = True
        elif ch == "$":
            m = re.match(r"\$[A-Za-z_0-9]*\$", sql_no_comments[i:])
            if m:
                in_dollar_tag = m.group(0)
                i += len(in_dollar_tag)
                continue
        elif ch == "(":
            depth += 1
        elif ch == ")":
            depth -= 1
            if depth < 0:
                raise AssertionError("Unmatched closing parenthesis ')' outside literals")
        i += 1

    if depth != 0:
        raise AssertionError(f"Unbalanced parentheses: remaining depth = {depth}")


def extract_create_table_blocks(sql_no_comments: str) -> dict[str, tuple[int, str]]:
    """Return {table_name: (start_offset, body)} for every public.<table> definition."""
    blocks: dict[str, tuple[int, str]] = {}
    pattern = re.compile(
        r"create\s+table\s+(?:if\s+not\s+exists\s+)?public\.([a-z_][a-z0-9_]*)\s*\(",
        re.IGNORECASE,
    )
    for match in pattern.finditer(sql_no_comments):
        table = match.group(1).lower()
        pos = match.end() - 1
        depth = 0
        i = pos
        while i < len(sql_no_comments):
            c = sql_no_comments[i]
            if c == "(":
                depth += 1
            elif c == ")":
                depth -= 1
                if depth == 0:
                    blocks[table] = (match.start(), sql_no_comments[pos : i + 1])
                    break
            i += 1
        else:
            raise AssertionError(f"Unclosed CREATE TABLE block for public.{table}")
    return blocks


def extract_function_blocks(sql_no_comments: str) -> dict[str, str]:
    """Extract CREATE OR REPLACE FUNCTION ... statement spans per function signature."""
    funcs: dict[str, str] = {}
    pattern = re.compile(
        r"create\s+(?:or\s+replace\s+)?function\s+public\.([a-z_][a-z0-9_]*)\s*\(([^)]*)\)",
        re.IGNORECASE,
    )
    matches = list(pattern.finditer(sql_no_comments))
    for idx, m in enumerate(matches):
        name = m.group(1).lower()
        end = matches[idx + 1].start() if idx + 1 < len(matches) else len(sql_no_comments)
        # Bound closely to next semicolon after closing $$;
        body_slice = sql_no_comments[m.start() : end]
        funcs[name] = body_slice
    return funcs


def assert_all(conditions: Iterable[tuple[bool, str]]) -> list[str]:
    failures = []
    for ok, message in conditions:
        if not ok:
            failures.append(message)
    return failures


def validate() -> int:
    if not MIGRATION_PATH.exists():
        print(f"ERROR: Missing migration file: {MIGRATION_PATH}", file=sys.stderr)
        return 1

    raw_sql = MIGRATION_PATH.read_text(encoding="utf-8")
    cleaned = strip_sql_comments(raw_sql)
    check_balanced_parentheses(cleaned)

    tables = extract_create_table_blocks(cleaned)
    funcs = extract_function_blocks(cleaned)
    low = cleaned.lower()

    checks: list[tuple[bool, str]] = []

    # 1. All 15 tables exist and FKs reference previously created public tables
    checks.append((set(tables.keys()) == set(EXPECTED_TABLES), f"Expected 15 tables, got {sorted(tables.keys())}"))
    for tbl, (pos, body) in tables.items():
        for fk_match in re.finditer(r"references\s+public\.([a-z_][a-z0-9_]*)\s*\(", body, re.IGNORECASE):
            target = fk_match.group(1).lower()
            checks.append((target in tables, f"Table {tbl} references unknown table {target}"))
            if target in tables:
                checks.append(
                    (tables[target][0] < pos, f"FK order violation: public.{tbl} declared before public.{target}")
                )

    # 2. RLS enabled & REVOKE ALL FROM public, anon, authenticated on all 15 tables
    for tbl in EXPECTED_TABLES:
        checks.append(
            (bool(re.search(rf"alter\s+table\s+public\.{tbl}\s+enable\s+row\s+level\s+security", low)), f"Missing RLS enable on {tbl}")
        )
        checks.append(
            (bool(re.search(rf"revoke\s+all\s+on\s+table\s+public\.{tbl}\s+from\s+public,\s*anon,\s*authenticated", low)), f"Missing REVOKE ALL on {tbl}")
        )

    # 3. Client write lockdown on server-only monetization tables
    server_write_tables = [
        "episode_unlocks",
        "series_purchases",
        "daily_ad_limits",
        "subscriptions",
        "payment_transactions",
        "admin_users",
    ]
    for tbl in server_write_tables:
        client_write = re.search(
            rf"grant\s+(?:insert|update|delete|all)\s+(?:[^;]*\s+)?on\s+table\s+public\.{tbl}\s+to\s+(?:public|anon|authenticated)",
            low,
        )
        checks.append((client_write is None, f"Client write grant leaked on public.{tbl}"))

    # 4. Series purchases 24-hour model & transaction reuse prevention
    sp_body = tables["series_purchases"][1].lower()
    checks.append(("expires_at timestamptz not null" in re.sub(r"\s+", " ", sp_body), "series_purchases missing expires_at timestamptz not null"))
    checks.append((bool(re.search(r"interval\s+'24 hours'", sp_body)), "series_purchases missing 24-hour interval"))
    checks.append(("extract(epoch from (expires_at - purchased_at)) = 86400" in re.sub(r"\s+", " ", sp_body), "series_purchases missing exact 24h (86400s) check constraint"))
    checks.append((bool(re.search(r"transaction_id\s+uuid\s+not\s+null\s+unique\s+references\s+public\.payment_transactions", sp_body)), "series_purchases.transaction_id must be NOT NULL UNIQUE FK"))
    checks.append(("unique (user_id, series_id)" not in re.sub(r"\s+", " ", sp_body), "series_purchases must NOT have unique (user_id, series_id) blocking repeat 24h passes"))
    for st in ("'active'", "'expired'", "'refunded'", "'revoked'"):
        checks.append((st in sp_body, f"series_purchases status check missing {st}"))
    checks.append(("idx_series_purchases_active_access" in low, "Missing partial active access index on series_purchases"))

    # 5. Refund cascade & integrity guard triggers
    checks.append(("create trigger trg_series_purchases_integrity" in low, "Missing trg_series_purchases_integrity trigger"))
    checks.append(("create trigger trg_payment_transactions_refund_sync" in low, "Missing trg_payment_transactions_refund_sync trigger"))
    checks.append(("create trigger trg_payment_transactions_verified_at" in low, "Missing trg_payment_transactions_verified_at trigger"))

    # 6. Episode unlocks rewarded-ad verification constraint & column hiding
    eu_body = re.sub(r"\s+", " ", tables["episode_unlocks"][1].lower())
    checks.append(("ad_verification_id text unique" in eu_body, "episode_unlocks.ad_verification_id must be unique"))
    checks.append(("unlock_source <> 'rewarded_ad' or (ad_verification_id is not null" in eu_body, "episode_unlocks missing non-empty ad_verification_id check for rewarded_ad"))

    ep_grant = re.search(r"grant\s+select\s*\(([^)]+)\)\s*on\s+table\s+public\.episodes\s+to\s+anon,\s*authenticated", low)
    checks.append((ep_grant is not None and "video_asset_id" not in ep_grant.group(1), "episodes select grant must hide video_asset_id"))
    pt_grant = re.search(r"grant\s+select\s*\(([^)]+)\)\s*on\s+table\s+public\.payment_transactions\s+to\s+authenticated", low)
    checks.append(
        (pt_grant is not None and "raw_verification_payload" not in pt_grant.group(1) and "provider_purchase_token_hash" not in pt_grant.group(1),
         "payment_transactions select grant must hide raw_verification_payload & provider_purchase_token_hash")
    )
    checks.append(("exists ( select 1 from public.series s where s.id = series_id" in re.sub(r"\s+", " ", low), "episodes RLS policy must verify parent series publication state"))

    # 7. SECURITY DEFINER & search_path & service_role-only checks on all functions
    server_only_rpcs = [
        "is_active_admin(uuid)",
        "has_active_series_purchase(uuid, uuid)",
        "grant_series_purchase_server(uuid, uuid, uuid)",
        "grant_rewarded_ad_unlock_server(uuid, uuid, uuid, text)",
        "check_episode_entitlement_server(uuid, uuid)",
    ]
    for sig in server_only_rpcs:
        fn_name = sig.split("(")[0]
        checks.append((fn_name in funcs, f"Missing server-only function public.{fn_name}"))
        esc = re.escape(sig.lower())
        checks.append((bool(re.search(rf"revoke\s+all\s+on\s+function\s+public\.{esc}\s+from\s+public,\s*anon,\s*authenticated", low)), f"Function public.{sig} not revoked from public/anon/authenticated"))
        checks.append((bool(re.search(rf"grant\s+execute\s+on\s+function\s+public\.{esc}\s+to\s+service_role", low)), f"Function public.{sig} missing service_role execute grant"))

    for fn_name, fn_span in funcs.items():
        checks.append(("set search_path = pg_catalog, public" in fn_span.lower(), f"Function public.{fn_name} missing locked search_path"))

    # Verify rewarded_ad quota check uses Asia/Kolkata and limit 10
    grant_ad_span = funcs.get("grant_rewarded_ad_unlock_server", "").lower()
    checks.append(("asia/kolkata" in grant_ad_span and "v_used >= 10" in grant_ad_span, "grant_rewarded_ad_unlock_server missing Asia/Kolkata 10/day enforcement"))
    checks.append(("for update" in grant_ad_span, "grant_rewarded_ad_unlock_server missing row lock FOR UPDATE"))

    # Verify grant_series_purchase_server explicitly validates series existence, INR currency,
    # and amount_paise = series.series_price_paise BEFORE inserting into series_purchases
    grant_sp_norm = re.sub(r"\s+", " ", funcs.get("grant_series_purchase_server", "").lower())
    insert_pos = grant_sp_norm.find("insert into public.series_purchases")
    series_pos = grant_sp_norm.find("from public.series s where s.id = p_series_id")
    currency_pos = grant_sp_norm.find("v_tx.currency is distinct from 'inr'")
    amount_pos = grant_sp_norm.find("v_tx.amount_paise is distinct from v_series.series_price_paise")
    checks.append((insert_pos != -1, "grant_series_purchase_server missing INSERT INTO public.series_purchases"))
    checks.append((series_pos != -1 and series_pos < insert_pos, "grant_series_purchase_server must verify series existence before insert"))
    checks.append((currency_pos != -1 and currency_pos < insert_pos, "grant_series_purchase_server must check currency = 'INR' before insert"))
    checks.append((amount_pos != -1 and amount_pos < insert_pos, "grant_series_purchase_server must check amount_paise = series.series_price_paise before insert"))

    # Verify guard_series_purchase_integrity also enforces currency & series price on INSERT
    guard_sp_norm = re.sub(r"\s+", " ", funcs.get("guard_series_purchase_integrity", "").lower())
    checks.append(("v_tx.currency is distinct from 'inr'" in guard_sp_norm, "guard_series_purchase_integrity missing INR currency check"))
    checks.append(("v_tx.amount_paise is distinct from v_series.series_price_paise" in guard_sp_norm, "guard_series_purchase_integrity missing series_price_paise check"))

    # 7b. Additive migration 0002 checks (membership lifecycle, ₹699 isolation, sync RPCs)
    checks.append((MIGRATION_002_PATH.exists(), f"Missing additive migration {MIGRATION_002_PATH}"))
    if MIGRATION_002_PATH.exists():
        raw_sql_2 = MIGRATION_002_PATH.read_text(encoding="utf-8")
        cleaned_2 = strip_sql_comments(raw_sql_2)
        check_balanced_parentheses(cleaned_2)
        funcs_2 = extract_function_blocks(cleaned_2)
        low_2 = cleaned_2.lower()

        checks.append(("latest_transaction_id" in low_2 and "revoked_at" in low_2, "Migration 0002 missing subscriptions lifecycle columns"))
        checks.append(("create trigger trg_subscriptions_integrity" in low_2, "Migration 0002 missing trg_subscriptions_integrity"))
        checks.append(("create trigger trg_payment_transactions_sub_refund_sync" in low_2, "Migration 0002 missing trg_payment_transactions_sub_refund_sync"))
        checks.append(("'subscription_initial', 'subscription_renewal'" in low_2 and "series_purchase" not in funcs_2.get("guard_subscription_integrity", "").lower().split("transaction_type not in")[1].split(";")[0], "guard_subscription_integrity must reject non-subscription transaction types"))
        checks.append(("69900" in funcs_2.get("sync_subscription_server", ""), "sync_subscription_server missing 69900 paise (₹699) check"))

        m2_server_only = [
            "has_active_membership(uuid)",
            "sync_subscription_server(uuid, uuid, text, text, text, text, timestamptz, timestamptz, boolean, jsonb)",
            "check_episode_entitlement_server(uuid, uuid)",
            "expire_lapsed_entitlements_server()",
        ]
        for sig in m2_server_only:
            fn_name = sig.split("(")[0]
            checks.append((fn_name in funcs_2, f"Migration 0002 missing public.{fn_name}"))
            esc = re.escape(sig.lower())
            checks.append((bool(re.search(rf"revoke\s+all\s+on\s+function\s+public\.{esc}\s+from\s+public,\s*anon,\s*authenticated", low_2)), f"Migration 0002 public.{sig} not revoked from clients"))
            checks.append((bool(re.search(rf"grant\s+execute\s+on\s+function\s+public\.{esc}\s+to\s+service_role", low_2)), f"Migration 0002 public.{sig} missing service_role grant"))

        checks.append(("revoke all on function public.get_my_monetization_state() from public, anon" in low_2, "get_my_monetization_state must be revoked from public, anon"))
        checks.append(("auth.uid()" in funcs_2.get("get_my_monetization_state", "").lower(), "get_my_monetization_state must scope strictly to auth.uid()"))

        for fn_name, fn_span in funcs_2.items():
            checks.append(("set search_path = pg_catalog, public" in fn_span.lower(), f"Migration 0002 public.{fn_name} missing locked search_path"))

        checks.append(("service_role_key" not in raw_sql_2.lower() and "sk_live" not in raw_sql_2.lower(), "Potential secret key string found in migration 0002"))

    # Verify no hardcoded secret-looking tokens
    checks.append(("service_role_key" not in raw_sql.lower() and "sk_live" not in raw_sql.lower(), "Potential secret key string found in migration"))

    # 8. DATABASE_SCHEMA.md sync sanity
    if SCHEMA_DOC_PATH.exists():
        doc_text = SCHEMA_DOC_PATH.read_text(encoding="utf-8").lower()
        for tok in ["expires_at", "unique (transaction_id)", "has_active_series_purchase", "grant_rewarded_ad_unlock_server", "check_episode_entitlement_server"]:
            checks.append((tok in doc_text, f"DATABASE_SCHEMA.md missing updated reference to {tok}"))

    failures = assert_all(checks)
    if failures:
        print("VALIDATION FAILED:", file=sys.stderr)
        for item in failures:
            print(f" - {item}", file=sys.stderr)
        return 1

    print(f"OK: Passed {len(checks)} static SQL & security checks on {MIGRATION_PATH.relative_to(ROOT)}")
    print(f"    Tables verified ({len(tables)}): {', '.join(EXPECTED_TABLES)}")
    print(f"    Functions verified ({len(funcs)}): {', '.join(sorted(funcs.keys()))}")
    return 0


if __name__ == "__main__":
    raise SystemExit(validate())
