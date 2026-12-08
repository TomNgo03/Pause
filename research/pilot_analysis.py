"""Analyze approved, de-identified exports locally. Use --synthetic for a pipeline check."""
import argparse
import json
import random
import statistics
from pathlib import Path
from uuid import UUID

CONDITIONS = ("Fixed 25", "Rule based", "LinUCB")
TOP_FIELDS = {"schema", "participant", "condition", "withdrawn", "events"}
EVENT_FIELDS = {"relativeDay", "duration", "completed", "intention", "perceivedControl", "accepted",
                "overridden", "interventionCount", "technicalError"}


def validate(record):
    if set(record) != TOP_FIELDS or type(record["schema"]) is not int or record["schema"] != 1:
        raise ValueError("Unexpected export schema")
    UUID(record["participant"])
    if record["condition"] not in CONDITIONS or type(record["withdrawn"]) is not bool:
        raise ValueError("Invalid study metadata")
    if not isinstance(record["events"], list) or len(record["events"]) > 300:
        raise ValueError("Invalid event list")
    for event in record["events"]:
        if not set(event) <= EVENT_FIELDS:
            raise ValueError("Unexpected event field")
        for field, cap in (("relativeDay", 3650), ("duration", 1440), ("interventionCount", 2)):
            value = event.get(field)
            if type(value) is not int or not 0 <= value <= cap:
                raise ValueError(f"Invalid {field}")
        for field in ("completed", "accepted", "overridden", "technicalError"):
            if type(event.get(field)) is not bool:
                raise ValueError(f"Invalid {field}")
        for field in ("intention", "perceivedControl"):
            value = event.get(field)
            if value is not None and (type(value) not in (float, int) or value not in (0, 0.5, 1)):
                raise ValueError(f"Invalid {field}")
    return record


def mean(values):
    return statistics.mean(values) if values else None


def bootstrap(values, other=None):
    if len(values) < 2 or (other is not None and len(other) < 2):
        return None
    rng = random.Random(1900)
    draws = []
    for _ in range(2000):
        center = statistics.mean(rng.choices(values, k=len(values)))
        if other is not None:
            center -= statistics.mean(rng.choices(other, k=len(other)))
        draws.append(center)
    draws.sort()
    return [draws[50], draws[1949]]


def summarize(records):
    unique = {}
    for record in records:
        cleaned = validate(record)
        participant = UUID(cleaned["participant"])
        if participant in unique:
            raise ValueError("Use one export per participant")
        unique[participant] = cleaned
    groups, participant_outcomes = {}, {}
    for condition in CONDITIONS:
        matching = [r for r in unique.values() if r["condition"] == condition]
        active = [r for r in matching if not r["withdrawn"]]
        event_lists = [r["events"] for r in active]
        events = [row for rows in event_lists for row in rows]
        completed = [[float(row["intention"] == 1) for row in rows if row.get("intention") is not None] for rows in event_lists]
        rates = [statistics.mean(group) for group in completed if group]
        participant_outcomes[condition] = rates
        groups[condition] = {
            "participants": len(matching), "withdrawal_records": len(matching) - len(active),
            "sessions": len(events), "participants_with_intention": len(rates),
            "sessions_missing_intention": sum(row.get("intention") is None for row in events),
            "mean_participant_full_completion": mean(rates), "participant_bootstrap_95": bootstrap(rates),
            "mean_participant_control": mean([statistics.mean(values) for values in [
                [row["perceivedControl"] for row in rows if row.get("perceivedControl") is not None]
                for rows in event_lists] if values]),
            "accepted_sessions": sum(row["accepted"] for row in events),
            "reported_technical_errors": sum(row["technicalError"] for row in events),
        }
    fixed = participant_outcomes["Fixed 25"]
    contrasts = {}
    for condition in CONDITIONS[1:]:
        comparison = participant_outcomes[condition]
        contrasts[condition] = {"mean_difference_from_fixed": mean(comparison) - mean(fixed) if comparison and fixed else None,
                                "participant_bootstrap_95": bootstrap(comparison, fixed)}
    return {"conditions": groups, "contrasts": contrasts}


def synthetic():
    rng = random.Random(1900)
    return [dict(schema=1, participant=str(UUID(int=index + 1)), condition=CONDITIONS[index % 3],
                 withdrawn=index % 10 == 0, events=[
                     dict(relativeDay=day, duration=20, completed=True, intention=rng.choice([0, 0.5, 1, None]),
                          perceivedControl=rng.choice([0, 0.5, 1, None]), accepted=True, overridden=False,
                          interventionCount=0, technicalError=False) for day in range(index % 8)])
            for index in range(24)]


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("files", type=Path, nargs="*")
    parser.add_argument("--synthetic", action="store_true")
    args = parser.parse_args()
    if args.synthetic == bool(args.files):
        parser.error("Choose --synthetic or authorized local export files")
    records = synthetic() if args.synthetic else [json.loads(path.read_text()) for path in args.files]
    result = summarize(records)
    print(json.dumps({"source": "synthetic only" if args.synthetic else "approved participant exports", **result}, indent=2))
