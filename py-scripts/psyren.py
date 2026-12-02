#!/usr/bin/python3
"""psyren: yell at me shortly before an important event starts.

Usage:
    psyren.py        run forever in the background (started from startup.sh)
    psyren.py ack    rofi picker to (un)acknowledge today's upcoming events
"""

import datetime
import json
import os
import subprocess
import sys
import time
from pathlib import Path

AGENDA_JSON = Path("~/.cache/agenda.json").expanduser()
ACKS_JSON = Path("~/.cache/psyren.json").expanduser()
NOISEMAKER_SH = Path.home() / "dotfiles" / "sh-scripts" / "noisemaker" / "noisemaker.sh"

# calendar colors worth alarming for: the first word of each line is a color
# like #f691b2, and anything after it is a note to myself (e.g. calendar name)
COLORS_TXT = Path.home() / "dotfiles" / "config" / "psyren" / "colors.txt"

# how long before the start of an event the quiet heads-up goes off
HEADS_UP = datetime.timedelta(minutes=15)

# how long before the start of an event the real warning goes off
LEAD = datetime.timedelta(minutes=5)

# how long without keyboard/mouse input before I count as away from the computer
IDLE_LIMIT = datetime.timedelta(minutes=3)

# seconds between checks
POLL_SECONDS = 15

# acknowledgments of events older than this get dropped from psyren.json
FORGET_AFTER = datetime.timedelta(days=1)

type Event = dict[str, str]
type Key = tuple[str, datetime.datetime]  # (summary, start) identifies an event


# agenda {{{


def load_events() -> list[Event]:
    try:
        with open(AGENDA_JSON) as f:
            json_data = json.load(f)
    except OSError, json.JSONDecodeError:
        return []
    if not isinstance(json_data, list):
        return []
    return json_data


def start_of(event: Event) -> datetime.datetime:
    return datetime.datetime.fromisoformat(
        f"{event['start_date']}T{event['start_time']}"
    )


def key_of(event: Event) -> Key:
    return (event.get("summary", "").strip(), start_of(event))


def load_colors() -> set[str]:
    try:
        lines = COLORS_TXT.read_text().splitlines()
    except OSError:
        return set()
    return {line.split()[0].lower() for line in lines if line.strip()}


def is_important(event: Event, colors: set[str]) -> bool:
    all_day = event.get("start_time") == "00:00" and event.get("end_time") == "00:00"
    color = event.get("calendar_color", "").strip().lower()
    return not all_day and color in colors


def important_events() -> list[Event]:
    """Important events from the agenda, skipping any that are malformed."""
    colors = load_colors()
    events = []
    for event in load_events():
        try:
            if is_important(event, colors):
                start_of(event)
                events.append(event)
        except KeyError, TypeError, ValueError:
            continue
    return events


def summary_of(event: Event) -> str:
    summary = event.get("summary", "").strip()
    return "(busy)" if summary in ("", "NO_TITLE") else summary


# }}}
# acknowledgments {{{


def load_acks() -> set[Key]:
    """Acknowledged events; empty if psyren.json is missing or garbled."""
    try:
        with open(ACKS_JSON) as f:
            json_data = json.load(f)
        return {
            (entry["summary"], datetime.datetime.fromisoformat(entry["start"]))
            for entry in json_data
        }
    except OSError, json.JSONDecodeError, KeyError, TypeError, ValueError:
        return set()


def save_acks(acks: set[Key]) -> None:
    cutoff = datetime.datetime.now() - FORGET_AFTER
    json_data = [
        {"summary": summary, "start": start.isoformat(timespec="minutes")}
        for summary, start in sorted(acks, key=lambda k: (k[1], k[0]))
        if start > cutoff
    ]
    tmp = ACKS_JSON.with_suffix(".json.tmp")
    with open(tmp, "w") as f:
        json.dump(json_data, f, ensure_ascii=False, indent=2)
    os.replace(tmp, ACKS_JSON)


def set_ack(key: Key, acked: bool) -> None:
    acks = load_acks()
    if acked:
        acks.add(key)
    else:
        acks.discard(key)
    save_acks(acks)


# }}}
# notifications {{{


def at_computer() -> bool:
    try:
        result = subprocess.run(
            ["xprintidle"], capture_output=True, text=True, check=True
        )
        idle = datetime.timedelta(milliseconds=int(result.stdout))
    except OSError, ValueError, subprocess.CalledProcessError:
        return True  # can't tell, so err on the side of yelling
    return idle <= IDLE_LIMIT


def describe(event: Event, now: datetime.datetime) -> str:
    minutes = max(0, round((start_of(event) - now).total_seconds() / 60))
    line = f"{event['start_time']}  {summary_of(event)}  (in {minutes} min)"
    if location := event.get("location", "").strip():
        line += f"\n{location}"
    return line


def notify(urgency: str, title: str, body: str) -> None:
    subprocess.run(
        [
            "notify-send",
            f"--urgency={urgency}",
            "--icon=appointment-soon",
            "--app-name=psyren",
            title,
            body,
        ],
        check=False,
    )


class HeadsUp:
    """A heads-up notification still waiting for me to act on it."""

    def __init__(self, event: Event, now: datetime.datetime) -> None:
        # stay up until the real warning replaces it
        expire = start_of(event) - LEAD - now
        self.proc = subprocess.Popen(
            [
                "notify-send",
                "--urgency=normal",
                "--icon=appointment-soon",
                "--app-name=psyren",
                f"--expire-time={max(1, int(expire.total_seconds() * 1000))}",
                "--print-id",
                "--action=ack=Acknowledge",
                f"Upcoming: {summary_of(event)}",
                describe(event, now) + "\n(middle-click to acknowledge)",
            ],
            stdout=subprocess.PIPE,
            text=True,
        )
        assert self.proc.stdout is not None
        # --print-id prints the ID right away; the action only once it's chosen
        self.notification_id = self.proc.stdout.readline().strip()

    def result(self) -> str | None:
        """None while still open; otherwise the chosen action ("" if none)."""
        if self.proc.poll() is None:
            return None
        assert self.proc.stdout is not None
        return self.proc.stdout.read().strip()

    def close(self) -> None:
        if not self.notification_id.isdigit():
            return
        subprocess.run(
            [
                "gdbus",
                "call",
                "--session",
                "--dest=org.freedesktop.Notifications",
                "--object-path=/org/freedesktop/Notifications",
                "--method=org.freedesktop.Notifications.CloseNotification",
                self.notification_id,
            ],
            capture_output=True,
            check=False,
        )


def warn(acked: list[Event], unacked: list[Event], now: datetime.datetime) -> None:
    def title(events: list[Event]) -> str:
        return (
            "Meeting starting soon!" if len(events) == 1 else "Meetings starting soon!"
        )

    if unacked:
        subprocess.run([NOISEMAKER_SH, "B"], check=False)
        notify("critical", title(unacked), "\n".join(describe(e, now) for e in unacked))
    if acked:
        notify("normal", title(acked), "\n".join(describe(e, now) for e in acked))


# }}}
# main loop {{{


def daemon() -> None:
    heads_up_sent: set[Key] = set()
    warned: set[Key] = set()
    open_heads_ups: dict[Key, HeadsUp] = {}

    while True:
        now = datetime.datetime.now()
        events = important_events()
        acks = load_acks()

        # collect answers to heads-ups, and close the ones no longer needed
        for key, heads_up in list(open_heads_ups.items()):
            result = heads_up.result()
            if result is not None:
                if result == "ack":
                    set_ack(key, True)
                    acks.add(key)
                del open_heads_ups[key]
            elif key in acks or key in warned:
                heads_up.close()  # notify-send then exits; reaped next round

        heads_up_due: list[Event] = []
        warning_due: list[Event] = []
        for event in events:
            key = key_of(event)
            start = start_of(event)
            in_heads_up_window = start - HEADS_UP <= now < start - LEAD
            in_warning_window = start - LEAD <= now < start
            if in_heads_up_window and key not in heads_up_sent | acks:
                heads_up_due.append(event)
            elif in_warning_window and key not in warned:
                warning_due.append(event)

        if (heads_up_due or warning_due) and at_computer():
            for event in heads_up_due:
                open_heads_ups[key_of(event)] = HeadsUp(event, now)
                heads_up_sent.add(key_of(event))
            if warning_due:
                warn(
                    [e for e in warning_due if key_of(e) in acks],
                    [e for e in warning_due if key_of(e) not in acks],
                    now,
                )
                for event in warning_due:
                    warned.add(key_of(event))
                    if heads_up := open_heads_ups.get(key_of(event)):
                        heads_up.close()

        # forget events that are long gone so these don't grow forever
        cutoff = now - FORGET_AFTER
        heads_up_sent = {k for k in heads_up_sent if k[1] > cutoff}
        warned = {k for k in warned if k[1] > cutoff}

        time.sleep(POLL_SECONDS)


def pick_ack() -> None:
    """rofi picker that toggles acknowledgment of today's upcoming events."""
    now = datetime.datetime.now()
    acks = load_acks()
    events = sorted(
        (
            e
            for e in important_events()
            if now < start_of(e) and start_of(e).date() == now.date()
        ),
        key=start_of,
    )
    if not events:
        subprocess.run(
            ["rofi", "-e", "No upcoming important events today"], check=False
        )
        return

    lines = [
        f"{e['start_time']}  {'[*]' if key_of(e) in acks else '[-]'} {summary_of(e)}"
        for e in events
    ]
    result = subprocess.run(
        ["rofi", "-dmenu", "-i", "-format", "i", "-p", "psyren ([*] = acknowledged)"],
        input="\n".join(lines),
        capture_output=True,
        text=True,
        check=False,
    )
    try:
        key = key_of(events[int(result.stdout)])
    except ValueError, IndexError:
        return  # cancelled
    set_ack(key, key not in acks)


# }}}

if __name__ == "__main__":
    if sys.argv[1:] == ["ack"]:
        pick_ack()
    elif sys.argv[1:]:
        sys.exit(__doc__)
    else:
        daemon()
