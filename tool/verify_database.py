#!/usr/bin/env python3
"""Verifies the SQLite schema, catalog, and manual medication flow."""

from __future__ import annotations

import json
import sqlite3
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
SCHEMA = ROOT / "assets" / "database" / "migrations" / "001_initial.sql"
STRENGTHS_MIGRATION = (
    ROOT / "assets" / "database" / "migrations" /
    "003_medicine_strengths.sql"
)
SETTINGS_MIGRATION = (
    ROOT / "assets" / "database" / "migrations" /
    "004_app_settings.sql"
)
BLOOD_TYPE_MIGRATION = (
    ROOT / "assets" / "database" / "migrations" /
    "005_patient_blood_type.sql"
)
THEME_MODE_MIGRATION = (
    ROOT / "assets" / "database" / "migrations" /
    "006_theme_mode.sql"
)
NOTIFICATION_RELIABILITY_MIGRATION = (
    ROOT / "assets" / "database" / "migrations" /
    "007_notification_reliability.sql"
)
USER_MEDICINE_IMAGES_MIGRATION = (
    ROOT / "assets" / "database" / "migrations" /
    "008_user_medicine_images.sql"
)
BLOOD_PRESSURE_MIGRATION = (
    ROOT / "assets" / "database" / "migrations" /
    "009_blood_pressure_records.sql"
)
CATALOG = ROOT / "assets" / "catalog" / "catalog.template.json"

EXPECTED_GROUP_IDS = [
    "antihypertensives",
    "antidiabetics",
    "cardiovascular",
    "lipid_lowering",
    "renal",
    "antithrombotics",
    "other_user_medicines",
]

EXPECTED_CATALOG_MEDICINE_COUNTS = {
    "antihypertensives": 38,
    "antidiabetics": 31,
    "cardiovascular": 6,
    "lipid_lowering": 9,
    "renal": 15,
    "antithrombotics": 9,
}

EXPECTED_CATALOG_STRENGTH_COUNTS = {
    "antihypertensives": 106,
    "antidiabetics": 53,
    "cardiovascular": 17,
    "lipid_lowering": 19,
    "renal": 24,
    "antithrombotics": 23,
}


def apply_schema(connection: sqlite3.Connection) -> None:
    connection.execute("PRAGMA foreign_keys = ON")
    for path in (
        SCHEMA,
        STRENGTHS_MIGRATION,
        SETTINGS_MIGRATION,
        BLOOD_TYPE_MIGRATION,
        THEME_MODE_MIGRATION,
        NOTIFICATION_RELIABILITY_MIGRATION,
        USER_MEDICINE_IMAGES_MIGRATION,
        BLOOD_PRESSURE_MIGRATION,
    ):
        source = path.read_text(encoding="utf-8")
        for statement in source.split("-- statement-breakpoint"):
            if statement.strip():
                connection.execute(statement)


def verify_catalog() -> None:
    catalog = json.loads(CATALOG.read_text(encoding="utf-8"))
    groups = catalog["groups"]
    assert catalog["schema_version"] == 2
    assert [group["group_id"] for group in groups] == EXPECTED_GROUP_IDS
    assert [group["sort_order"] for group in groups] == list(range(1, 8))
    assert all(group["name_ar"].strip() for group in groups)
    assert all(group["name_en"].strip() for group in groups)
    medicines = catalog["medicines"]
    expected_medicine_count = sum(EXPECTED_CATALOG_MEDICINE_COUNTS.values())
    expected_strength_count = sum(EXPECTED_CATALOG_STRENGTH_COUNTS.values())
    assert len(medicines) == expected_medicine_count
    assert len({medicine["medicine_id"] for medicine in medicines}) == (
        expected_medicine_count
    )
    assert sum(len(medicine["strengths"]) for medicine in medicines) == (
        expected_strength_count
    )
    assert all(len(set(medicine["strengths"])) == len(medicine["strengths"])
               for medicine in medicines)
    assert all(
        medicine["review_status"] == "approved" for medicine in medicines
    )
    assert all(medicine["reviewed_by"].strip() for medicine in medicines)
    assert all(len(medicine["reviewed_at"].strip()) >= 10
               for medicine in medicines)
    assert all(
        medicine["primary_group_id"] != "other_user_medicines"
        for medicine in medicines
    )
    assert all(
        medicine["medicine_id"] != "semaglutide_rybelsus"
        for medicine in medicines
    )
    ready_images = [
        medicine for medicine in medicines
        if not medicine["image_file"].startswith("pending/")
    ]
    assert len(ready_images) == 83
    assert all(
        (ROOT / "assets" / "catalog" / medicine["image_file"]).is_file()
        for medicine in ready_images
    )
    assert all(
        medicine["image_permission_ref"] ==
        "pharmacist-supplied-to-project-owner-2026-09-02"
        for medicine in ready_images
    )
    actual_medicine_counts = {
        group_id: sum(
            medicine["primary_group_id"] == group_id
            for medicine in medicines
        )
        for group_id in EXPECTED_CATALOG_MEDICINE_COUNTS
    }
    assert actual_medicine_counts == EXPECTED_CATALOG_MEDICINE_COUNTS
    actual_strength_counts = {
        group_id: sum(
            len(medicine["strengths"])
            for medicine in medicines
            if medicine["primary_group_id"] == group_id
        )
        for group_id in EXPECTED_CATALOG_STRENGTH_COUNTS
    }
    assert actual_strength_counts == EXPECTED_CATALOG_STRENGTH_COUNTS


def verify_schema() -> None:
    connection = sqlite3.connect(":memory:")
    try:
        connection.row_factory = sqlite3.Row
        apply_schema(connection)
        tables = {
            row["name"]
            for row in connection.execute(
                "SELECT name FROM sqlite_master WHERE type = 'table'"
            )
        }
        expected = {
            "patient_profiles",
            "medicine_groups",
            "medicines",
            "medicine_strengths",
            "medicine_group_memberships",
            "catalog_metadata",
            "treatment_plans",
            "reminder_times",
            "dose_events",
            "scheduled_notifications",
            "app_settings",
            "blood_pressure_records",
        }
        assert expected <= tables
        assert connection.execute("PRAGMA foreign_keys").fetchone()[0] == 1
        medicine_columns = {
            row["name"]
            for row in connection.execute("PRAGMA table_info(medicines)")
        }
        assert "entry_type" in medicine_columns
        treatment_columns = {
            row["name"]
            for row in connection.execute("PRAGMA table_info(treatment_plans)")
        }
        assert "medicine_strength_id" in treatment_columns
        dose_columns = {
            row["name"]
            for row in connection.execute("PRAGMA table_info(dose_events)")
        }
        assert "snoozed_until_utc_ms" in dose_columns
        pressure_columns = {
            row["name"]
            for row in connection.execute(
                "PRAGMA table_info(blood_pressure_records)"
            )
        }
        assert {
            "record_id",
            "systolic_mm_hg",
            "diastolic_mm_hg",
            "recorded_at_utc_ms",
        } <= pressure_columns
        connection.execute(
            """
            INSERT INTO blood_pressure_records (
              systolic_mm_hg, diastolic_mm_hg,
              recorded_at_utc_ms, created_at_utc_ms, updated_at_utc_ms
            ) VALUES (120, 80, 1, 1, 1)
            """
        )
        try:
            connection.execute(
                "INSERT INTO blood_pressure_records "
                "(systolic_mm_hg, diastolic_mm_hg, recorded_at_utc_ms, "
                "created_at_utc_ms, updated_at_utc_ms) VALUES (80, 120, 1, 1, 1)"
            )
        except sqlite3.IntegrityError:
            pass
        else:
            raise AssertionError("Invalid blood pressure order was accepted")
        profile_columns = {
            row["name"]
            for row in connection.execute(
                "PRAGMA table_info(patient_profiles)"
            )
        }
        assert "blood_type" in profile_columns
        connection.execute(
            """
            INSERT INTO patient_profiles (
              profile_id, display_name, date_of_birth, gender, blood_type,
              created_at_utc_ms, updated_at_utc_ms
            ) VALUES (1, 'Test patient', '2000-01-01', NULL, 'AB-', 1, 1)
            """
        )
        blood_type = connection.execute(
            "SELECT blood_type FROM patient_profiles WHERE profile_id = 1"
        ).fetchone()[0]
        assert blood_type == "AB-"
        try:
            connection.execute(
                "UPDATE patient_profiles SET blood_type = 'invalid' "
                "WHERE profile_id = 1"
            )
        except sqlite3.IntegrityError:
            pass
        else:
            raise AssertionError("Invalid blood type was accepted")
        settings = connection.execute(
            "SELECT language_code, font_scale, theme_mode FROM app_settings "
            "WHERE settings_id = 1"
        ).fetchone()
        assert tuple(settings) == ("ar", 1.0, "system")
        verify_catalog_records(connection)
        verify_manual_schedule(connection)
        assert connection.execute("PRAGMA foreign_key_check").fetchall() == []
    finally:
        connection.close()


def verify_catalog_records(connection: sqlite3.Connection) -> None:
    catalog = json.loads(CATALOG.read_text(encoding="utf-8"))
    now = 1_700_000_000_000
    for group in catalog["groups"]:
        connection.execute(
            """
            INSERT INTO medicine_groups (
              group_id, name_ar, name_en, sort_order, is_active,
              updated_at_utc_ms
            ) VALUES (?, ?, ?, ?, 1, ?)
            """,
            (
                group["group_id"],
                group["name_ar"],
                group["name_en"],
                group["sort_order"],
                now,
            ),
        )
    for medicine in catalog["medicines"]:
        connection.execute(
            """
            INSERT INTO medicines (
              medicine_id, entry_type, scientific_name_ar,
              scientific_name_en, trade_name_ar, trade_name_en, strength,
              dosage_form_ar, dosage_form_en, description_ar, description_en,
              image_file, source_name, source_url, review_status,
              reviewed_by, reviewed_at, image_permission_ref, search_name_ar,
              search_name_en, is_active, updated_at_utc_ms
            ) VALUES (?, 'catalog', ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?,
                      ?, ?, ?, ?, 1, ?)
            """,
            (
                medicine["medicine_id"],
                medicine["scientific_name_ar"],
                medicine["scientific_name_en"],
                medicine["trade_name_ar"],
                medicine["trade_name_en"],
                None,
                medicine["dosage_form_ar"],
                medicine["dosage_form_en"],
                medicine["description_ar"],
                medicine["description_en"],
                medicine["image_file"],
                medicine["source_name"],
                medicine["source_url"],
                medicine["review_status"],
                medicine["reviewed_by"],
                medicine["reviewed_at"],
                medicine["image_permission_ref"],
                f'{medicine["scientific_name_ar"]} '
                f'{" ".join(medicine["strengths"])}',
                f'{medicine["scientific_name_en"]} '
                f'{" ".join(medicine["strengths"])}',
                now,
            ),
        )
        for order, strength in enumerate(medicine["strengths"], start=1):
            suffix = strength.lower().replace(".", "_").replace(" ", "_")
            connection.execute(
                """
                INSERT INTO medicine_strengths (
                  strength_id, medicine_id, strength, sort_order, is_active,
                  updated_at_utc_ms
                ) VALUES (?, ?, ?, ?, 1, ?)
                """,
                (
                    f'{medicine["medicine_id"]}_{suffix}',
                    medicine["medicine_id"],
                    strength,
                    order,
                    now,
                ),
            )
        for group_id in medicine["group_ids"]:
            connection.execute(
                "INSERT INTO medicine_group_memberships VALUES (?, ?, ?)",
                (
                    medicine["medicine_id"],
                    group_id,
                    int(group_id == medicine["primary_group_id"]),
                ),
            )
    count = connection.execute(
        "SELECT COUNT(*) FROM medicines WHERE entry_type = 'catalog'"
    ).fetchone()[0]
    assert count == sum(EXPECTED_CATALOG_MEDICINE_COUNTS.values())
    strength_count = connection.execute(
        "SELECT COUNT(*) FROM medicine_strengths"
    ).fetchone()[0]
    assert strength_count == sum(EXPECTED_CATALOG_STRENGTH_COUNTS.values())

    plan_cursor = connection.execute(
        """
        INSERT INTO treatment_plans (
          medicine_id, medicine_strength_id, start_date, end_date, status,
          created_at_utc_ms, updated_at_utc_ms
        ) VALUES (?, ?, ?, ?, 'active', ?, ?)
        """,
        (
            "amlodipine_amlodipine",
            "amlodipine_amlodipine_5_mg",
            "2026-08-19",
            "2026-09-19",
            now,
            now,
        ),
    )
    row = connection.execute(
        """
        SELECT m.medicine_id, ms.strength
        FROM treatment_plans tp
        JOIN medicines m ON m.medicine_id = tp.medicine_id
        JOIN medicine_strengths ms
          ON ms.strength_id = tp.medicine_strength_id
        WHERE tp.treatment_plan_id = ?
        """,
        (plan_cursor.lastrowid,),
    ).fetchone()
    assert tuple(row) == ("amlodipine_amlodipine", "5 mg")


def verify_upgrade_migration() -> None:
    connection = sqlite3.connect(":memory:")
    try:
        connection.execute(
            """
            CREATE TABLE medicines (
              medicine_id TEXT PRIMARY KEY,
              is_active INTEGER NOT NULL DEFAULT 1
            )
            """
        )
        source = (
            ROOT / "assets" / "database" / "migrations" /
            "002_user_medicines.sql"
        ).read_text(encoding="utf-8")
        for statement in source.split("-- statement-breakpoint"):
            if statement.strip():
                connection.execute(statement)
        columns = {
            row[1] for row in connection.execute("PRAGMA table_info(medicines)")
        }
        assert "entry_type" in columns
        indexes = {
            row[1] for row in connection.execute("PRAGMA index_list(medicines)")
        }
        assert "ix_medicines_entry_type" in indexes
    finally:
        connection.close()


def verify_strength_upgrade_migration() -> None:
    connection = sqlite3.connect(":memory:")
    try:
        connection.execute("PRAGMA foreign_keys = ON")
        source = SCHEMA.read_text(encoding="utf-8")
        for statement in source.split("-- statement-breakpoint"):
            if statement.strip():
                connection.execute(statement)
        source = STRENGTHS_MIGRATION.read_text(encoding="utf-8")
        for statement in source.split("-- statement-breakpoint"):
            if statement.strip():
                connection.execute(statement)
        tables = {
            row[0]
            for row in connection.execute(
                "SELECT name FROM sqlite_master WHERE type = 'table'"
            )
        }
        assert "medicine_strengths" in tables
        columns = {
            row[1]
            for row in connection.execute("PRAGMA table_info(treatment_plans)")
        }
        assert "medicine_strength_id" in columns
    finally:
        connection.close()


def verify_user_medicine_images_upgrade_migration() -> None:
    connection = sqlite3.connect(":memory:")
    try:
        connection.execute(
            """
            CREATE TABLE medicines (
              medicine_id TEXT PRIMARY KEY
            )
            """
        )
        source = USER_MEDICINE_IMAGES_MIGRATION.read_text(encoding="utf-8")
        for statement in source.split("-- statement-breakpoint"):
            if statement.strip():
                connection.execute(statement)
        columns = {
            row[1] for row in connection.execute("PRAGMA table_info(medicines)")
        }
        assert "user_image_path" in columns
        connection.execute(
            "INSERT INTO medicines (medicine_id, user_image_path) VALUES (?, ?)",
            ("test", "/private/medicine.jpg"),
        )
        assert connection.execute(
            "SELECT user_image_path FROM medicines WHERE medicine_id = 'test'"
        ).fetchone()[0] == "/private/medicine.jpg"
    finally:
        connection.close()


def verify_blood_pressure_upgrade_migration() -> None:
    connection = sqlite3.connect(":memory:")
    try:
        source = BLOOD_PRESSURE_MIGRATION.read_text(encoding="utf-8")
        for statement in source.split("-- statement-breakpoint"):
            if statement.strip():
                connection.execute(statement)
        connection.execute(
            "INSERT INTO blood_pressure_records "
            "(systolic_mm_hg, diastolic_mm_hg, recorded_at_utc_ms, "
            "created_at_utc_ms, updated_at_utc_ms) VALUES (130, 85, 1, 1, 1)"
        )
        assert connection.execute(
            "SELECT systolic_mm_hg, diastolic_mm_hg FROM blood_pressure_records"
        ).fetchone() == (130, 85)
    finally:
        connection.close()


def verify_blood_type_upgrade_migration() -> None:
    connection = sqlite3.connect(":memory:")
    try:
        connection.execute(
            """
            CREATE TABLE patient_profiles (
              profile_id INTEGER PRIMARY KEY,
              display_name TEXT NOT NULL,
              date_of_birth TEXT NOT NULL,
              gender TEXT,
              created_at_utc_ms INTEGER NOT NULL,
              updated_at_utc_ms INTEGER NOT NULL
            )
            """
        )
        connection.execute(
            """
            INSERT INTO patient_profiles VALUES (
              1, 'Existing patient', '1990-01-01', NULL, 1, 1
            )
            """
        )
        source = BLOOD_TYPE_MIGRATION.read_text(encoding="utf-8")
        for statement in source.split("-- statement-breakpoint"):
            if statement.strip():
                connection.execute(statement)
        row = connection.execute(
            "SELECT display_name, blood_type FROM patient_profiles "
            "WHERE profile_id = 1"
        ).fetchone()
        assert tuple(row) == ("Existing patient", None)
        connection.execute(
            "UPDATE patient_profiles SET blood_type = 'O+' "
            "WHERE profile_id = 1"
        )
        assert connection.execute(
            "SELECT blood_type FROM patient_profiles WHERE profile_id = 1"
        ).fetchone()[0] == "O+"
    finally:
        connection.close()


def verify_theme_mode_upgrade_migration() -> None:
    connection = sqlite3.connect(":memory:")
    try:
        source = SETTINGS_MIGRATION.read_text(encoding="utf-8")
        for statement in source.split("-- statement-breakpoint"):
            if statement.strip():
                connection.execute(statement)
        source = THEME_MODE_MIGRATION.read_text(encoding="utf-8")
        for statement in source.split("-- statement-breakpoint"):
            if statement.strip():
                connection.execute(statement)
        row = connection.execute(
            "SELECT language_code, font_scale, theme_mode FROM app_settings "
            "WHERE settings_id = 1"
        ).fetchone()
        assert tuple(row) == ("ar", 1.0, "system")
        connection.execute(
            "UPDATE app_settings SET theme_mode = 'dark' "
            "WHERE settings_id = 1"
        )
        assert connection.execute(
            "SELECT theme_mode FROM app_settings WHERE settings_id = 1"
        ).fetchone()[0] == "dark"
    finally:
        connection.close()


def verify_notification_reliability_upgrade_migration() -> None:
    connection = sqlite3.connect(":memory:")
    try:
        connection.execute("PRAGMA foreign_keys = ON")
        for path in (
            SCHEMA,
            STRENGTHS_MIGRATION,
            SETTINGS_MIGRATION,
            BLOOD_TYPE_MIGRATION,
            THEME_MODE_MIGRATION,
        ):
            source = path.read_text(encoding="utf-8")
            for statement in source.split("-- statement-breakpoint"):
                if statement.strip():
                    connection.execute(statement)
        connection.execute(
            """
            INSERT INTO medicines (
              medicine_id, scientific_name_ar, scientific_name_en,
              trade_name_ar, trade_name_en, strength, dosage_form_ar,
              dosage_form_en, description_ar, description_en, image_file,
              source_name, source_url, review_status, image_permission_ref,
              search_name_ar, search_name_en, updated_at_utc_ms
            ) VALUES (
              'legacy_med', 'دواء', 'Medicine', 'دواء', 'Medicine', '5 mg',
              'أقراص', 'Tablets', 'وصف', 'Description', 'not_applicable',
              'Test', 'local://test', 'draft', 'not_applicable', 'دواء',
              'medicine', 1
            )
            """
        )
        connection.execute(
            """
            INSERT INTO medicine_strengths (
              strength_id, medicine_id, strength, sort_order, updated_at_utc_ms
            ) VALUES ('legacy_med_5_mg', 'legacy_med', '5 mg', 1, 1)
            """
        )
        plan_id = connection.execute(
            """
            INSERT INTO treatment_plans (
              medicine_id, start_date, end_date, status,
              created_at_utc_ms, updated_at_utc_ms
            ) VALUES (
              'legacy_med', '2026-01-01', '2026-12-31', 'active', 1, 1
            )
            """
        ).lastrowid
        source = NOTIFICATION_RELIABILITY_MIGRATION.read_text(
            encoding="utf-8"
        )
        for statement in source.split("-- statement-breakpoint"):
            if statement.strip():
                connection.execute(statement)

        dose_columns = {
            row[1]
            for row in connection.execute("PRAGMA table_info(dose_events)")
        }
        assert "snoozed_until_utc_ms" in dose_columns
        strength_id = connection.execute(
            "SELECT medicine_strength_id FROM treatment_plans "
            "WHERE treatment_plan_id = ?",
            (plan_id,),
        ).fetchone()[0]
        assert strength_id == "legacy_med_5_mg"
    finally:
        connection.close()


def verify_manual_schedule(connection: sqlite3.Connection) -> None:
    now = 1_700_000_000_000
    connection.execute(
        """
        INSERT INTO medicines (
          medicine_id, entry_type, scientific_name_ar, scientific_name_en,
          trade_name_ar, trade_name_en, strength, dosage_form_ar,
          dosage_form_en, description_ar, description_en, image_file,
          source_name, source_url, review_status, image_permission_ref,
          search_name_ar, search_name_en, is_active, updated_at_utc_ms
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """,
        (
            "user_test",
            "user",
            "دواء تجريبي",
            "Test medicine",
            "دواء تجريبي",
            "Test medicine",
            "5 mg",
            "إدخال يدوي",
            "User entry",
            "اختبار محلي",
            "Local test",
            "not_applicable",
            "User entry",
            "local://user/user_test",
            "draft",
            "not_applicable",
            "دواء تجريبي 5 mg",
            "test medicine 5 mg",
            1,
            now,
        ),
    )
    connection.execute(
        "INSERT INTO medicine_group_memberships VALUES (?, ?, ?)",
        ("user_test", "other_user_medicines", 1),
    )
    plan_cursor = connection.execute(
        """
        INSERT INTO treatment_plans (
          medicine_id, start_date, end_date, status,
          created_at_utc_ms, updated_at_utc_ms
        ) VALUES (?, ?, ?, ?, ?, ?)
        """,
        ("user_test", "2026-08-18", "2026-09-18", "active", now, now),
    )
    plan_id = plan_cursor.lastrowid
    reminder_cursor = connection.execute(
        """
        INSERT INTO reminder_times (
          treatment_plan_id, minute_of_day, is_active, created_at_utc_ms
        ) VALUES (?, ?, ?, ?)
        """,
        (plan_id, 480, 1, now),
    )
    row = connection.execute(
        """
        SELECT m.entry_type, tp.status, rt.minute_of_day
        FROM medicines m
        JOIN treatment_plans tp ON tp.medicine_id = m.medicine_id
        JOIN reminder_times rt
          ON rt.treatment_plan_id = tp.treatment_plan_id
        WHERE m.medicine_id = 'user_test'
        """
    ).fetchone()
    assert tuple(row) == ("user", "active", 480)

    reminder_id = reminder_cursor.lastrowid
    dose_cursor = connection.execute(
        """
        INSERT INTO dose_events (
          treatment_plan_id, reminder_time_id, local_date, timezone_id,
          scheduled_for_utc_ms, status, created_at_utc_ms, updated_at_utc_ms
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
        """,
        (
            plan_id,
            reminder_id,
            "2026-08-18",
            "Africa/Tripoli",
            now,
            "pending",
            now,
            now,
        ),
    )
    dose_id = dose_cursor.lastrowid
    for alert_index, (kind, delay_minutes) in enumerate(
        (
            ("primary", 0),
            ("repeat_1", 5),
            ("repeat_2", 10),
            ("repeat_3", 15),
        )
    ):
        connection.execute(
            """
            INSERT INTO scheduled_notifications (
              notification_id, dose_event_id, notification_kind,
              scheduled_for_utc_ms, state
            ) VALUES (?, ?, ?, ?, 'pending')
            """,
            (
                dose_id * 10 + alert_index,
                dose_id,
                kind,
                now + delay_minutes * 60_000,
            ),
        )
    notification_count = connection.execute(
        """
        SELECT COUNT(*)
        FROM scheduled_notifications
        WHERE dose_event_id = ? AND state = 'pending'
        """,
        (dose_id,),
    ).fetchone()[0]
    assert notification_count == 4

    connection.execute(
        """
        UPDATE scheduled_notifications
        SET state = 'cancelled'
        WHERE dose_event_id = ? AND state = 'pending'
        """,
        (dose_id,),
    )
    connection.execute(
        """
        UPDATE dose_events
        SET snooze_count = snooze_count + 1,
            last_snoozed_at_utc_ms = ?,
            snoozed_until_utc_ms = ?,
            updated_at_utc_ms = ?
        WHERE dose_event_id = ? AND status = 'pending' AND snooze_count < 3
        """,
        (now + 120_000, now + 420_000, now + 120_000, dose_id),
    )
    connection.execute(
        """
        INSERT INTO scheduled_notifications (
          notification_id, dose_event_id, notification_kind,
          scheduled_for_utc_ms, state
        ) VALUES (?, ?, 'snooze', ?, 'pending')
        """,
        (dose_id * 10 + 4, dose_id, now + 420_000),
    )
    snooze_row = connection.execute(
        """
        SELECT de.snooze_count, de.snoozed_until_utc_ms,
               sn.notification_kind, sn.state
        FROM dose_events de
        JOIN scheduled_notifications sn
          ON sn.dose_event_id = de.dose_event_id
        WHERE de.dose_event_id = ? AND sn.notification_kind = 'snooze'
        """,
        (dose_id,),
    ).fetchone()
    assert tuple(snooze_row) == (
        1,
        now + 420_000,
        "snooze",
        "pending",
    )

    for extra_snooze in range(2):
        changed = connection.execute(
            """
            UPDATE dose_events
            SET snooze_count = snooze_count + 1,
                last_snoozed_at_utc_ms = ?,
                snoozed_until_utc_ms = ?,
                updated_at_utc_ms = ?
            WHERE dose_event_id = ?
              AND status = 'pending'
              AND snooze_count < 3
            """,
            (
                now + (extra_snooze + 3) * 60_000,
                now + (extra_snooze + 8) * 60_000,
                now + (extra_snooze + 3) * 60_000,
                dose_id,
            ),
        ).rowcount
        assert changed == 1
    blocked_snooze = connection.execute(
        """
        UPDATE dose_events
        SET snooze_count = snooze_count + 1
        WHERE dose_event_id = ?
          AND status = 'pending'
          AND snooze_count < 3
        """,
        (dose_id,),
    ).rowcount
    assert blocked_snooze == 0
    assert connection.execute(
        "SELECT snooze_count FROM dose_events WHERE dose_event_id = ?",
        (dose_id,),
    ).fetchone()[0] == 3

    connection.execute(
        """
        UPDATE dose_events
        SET status = 'taken', taken_at_utc_ms = ?, updated_at_utc_ms = ?
        WHERE dose_event_id = ?
        """,
        (now + 60_000, now + 60_000, dose_id),
    )
    connection.execute(
        """
        UPDATE scheduled_notifications
        SET state = 'cancelled'
        WHERE dose_event_id = ? AND state = 'pending'
        """,
        (dose_id,),
    )
    dose_row = connection.execute(
        "SELECT status, taken_at_utc_ms FROM dose_events WHERE dose_event_id = ?",
        (dose_id,),
    ).fetchone()
    assert tuple(dose_row) == ("taken", now + 60_000)
    pending_count = connection.execute(
        """
        SELECT COUNT(*)
        FROM scheduled_notifications
        WHERE dose_event_id = ? AND state = 'pending'
        """,
        (dose_id,),
    ).fetchone()[0]
    assert pending_count == 0


def main() -> None:
    verify_catalog()
    verify_schema()
    verify_upgrade_migration()
    verify_strength_upgrade_migration()
    verify_blood_type_upgrade_migration()
    verify_theme_mode_upgrade_migration()
    verify_notification_reliability_upgrade_migration()
    verify_user_medicine_images_upgrade_migration()
    verify_blood_pressure_upgrade_migration()
    print(
        "Database migrations through version 9, 7 groups, 108 catalog medicines, "
        "242 catalog strengths, 83 pharmacist-supplied package images, "
        "dose flow, blood pressure records, snooze persistence, and notification records verified."
    )


if __name__ == "__main__":
    main()
