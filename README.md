# Home Assistant Automations and Scripts

This repository contains a Home Assistant automation that pre-conditions
thermostats for calendar events, along with scripts that summarize upcoming
events and report scheduled locations from `calendar.commons_remote`.

## Files

### `src/sched_script.yaml` — thermostat pre-conditioning automation

This automation adjusts climate entities in Home Assistant areas associated
with calendar meetings. In this automation, an event's **start** means the
meeting start time (when pre-conditioning runs, 30 minutes beforehand); its
**end** means the meeting end time (when the reset is considered):

- **30 minutes before a meeting starts:** sets the event setpoints to 70°F heat
  and 77°F cool.
- **When a meeting ends:** restores the default setpoints of 65°F heat and
  78°F cool, unless another meeting for the same area starts within the next
  30 minutes. This includes back-to-back meetings in the same room: the
  thermostat is not reset between them.
- **Manual test:** listens for the `test_commons_hvac` event and uses the same
  event setpoints as a calendar start.

The event's `location` may contain multiple comma-separated area names. Entries
may be plain Home Assistant area names or prefixed with `The Commons - `. The
automation removes that prefix, trims whitespace, and looks up each name in the
`area_mappings` table in the YAML. Matching is case-insensitive. The table maps
calendar location labels (left column) to the exact Home Assistant area names
(right column):

| Calendar location label | Home Assistant area |
| --- | --- |
| `Hybrid` | `Hybrid - Main Entry` |
| `Mini Conference` | `Hybrid - Main Entry` |
| `Library Conference Room` | `Office and Library Conference Rooms` |
| `Office Conference Room` | `Office and Library Conference Rooms` |
| `Office Conference Ro` | `Office and Library Conference Rooms` |

For example, `The Commons - Hybrid` resolves to the `Hybrid - Main Entry`
area. If a location label is not in the table, it is used as the area name
without mapping. Edit `area_mappings` in `src/sched_script.yaml` when calendar
labels or Home Assistant area names change.

For each matched area, the automation finds its `climate.*` entities and sets
their low and high targets. It retries up to five times, with a 30-second delay
between attempts, and logs the result. A failed update also creates a
persistent notification. Thermostats whose Home Assistant friendly names are
listed in `thermostat_exceptions` in `src/sched_script.yaml` are excluded from
setpoint changes. The list currently contains `Hybrid CR`; matching is
case-insensitive.

#### Setpoint values

The four setpoints are currently hardcoded in the `variables` section of
`src/sched_script.yaml`:

| Variable | Current value | Used when |
| --- | ---: | --- |
| `event_heat` | 70°F | An event is starting (area is occupied)|
| `event_cool` | 77°F | An event is starting (area is occupied) |
| `default_heat` | 65°F | An event ends and its area can be reset (area no longer occupied) |
| `default_cool` | 78°F | An event ends and its area can be reset area no longer occupied) |

These are not read from the calendar or another Home Assistant helper. To
change the temperatures, edit the corresponding values in that YAML file.
`event_heat` and `default_heat` set the thermostats' low (heating) targets;
`event_cool` and `default_cool` set their high (cooling) targets. The values
are in Fahrenheit.

#### Test mode

`test_commons_hvac` and `input_boolean.commons_hvac_test_mode` are independent
controls. Firing the `test_commons_hvac` event triggers a manual test run; the
test-mode helper does not trigger an event or run the automation. The helper
only controls whether the automation applies setpoints:

- **On:** the automation logs the areas, thermostats, and intended setpoints,
  but skips all calls that change thermostat temperatures. This applies to
  calendar triggers as well as manual test events.
- **Off:** the automation can apply the setpoints normally.

To set it up, create a **Toggle** helper in **Settings → Devices & services →
Helpers**. Name it, for example, “Commons HVAC Test Mode,” and make sure its
entity ID is exactly `input_boolean.commons_hvac_test_mode`. Then turn the
helper on or off from the Helpers page or a dashboard toggle. Turn it **on**
before testing to avoid changing thermostat settings; turn it **off** when
you want the automation to control thermostats.

To run a manual test without changing thermostat settings, use both controls
as follows:

1. Turn on `input_boolean.commons_hvac_test_mode` so no thermostat settings
   are changed.
2. In Home Assistant, open **Developer Tools → Events**.
3. Under **Fire an event**, enter this as the **Event type**:

   ```text
   test_commons_hvac
   ```

   Paste the meeting info to simulate into **Event data**:

```yaml
location: "The Commons - Gym"
summary: "Pickleball (Daly) RT3"
start: "2026-12-01T10:00:00-05:00"
end: "2026-12-01T11:00:00-05:00"
```

4. Click **Fire Event**. Check the automation trace or Home Assistant logs to
   confirm the event was handled and review the areas, thermostats, and
   setpoints. With test mode on, the automation logs the intended changes
   without setting the thermostats.

`location` determines the areas to process; the other fields provide event
details for the automation's logs. `summary`, `start`, and `end` have defaults
if omitted. This manual event exercises the event-start path; it does not
require a matching calendar event.

### `src/get_event_summary.yaml` — calendar event summary

This script fetches events from `calendar.commons_remote` for the next 24 hours,
starting today, then keeps events whose location begins with `The Commons`
(case-insensitive). It creates a persistent notification titled
**The Commons - Upcoming Events** with each matching event's summary, time,
location, and description when present. It also fires the
`update_calendar_summary` Home Assistant event with the filtered list in its
`events` field. If there are no matches, the notification says so.

### `list_locations.yaml` — list calendar locations

Use this script to find the event and meeting locations in the schedule for a
chosen date range. It fetches events from `calendar.commons_remote` (currently
October 1 through December 31, 2026), then splits
comma-separated location values, trims whitespace, keeps unique locations
whose text starts with `The Commons` (case-insensitive), sorts them
case-insensitively, and displays the results in a persistent notification.
Run the script from Home Assistant's Scripts page to generate the report.

The queried date range is hardcoded in the script's `start_date_time` and
`end_date_time` fields. Update those values when using it for another period.
The notification title and empty-results message are also currently worded for
October-November 2026, so update them in the script if the date range changes.

## Home Assistant setup

Both YAML files refer to the calendar entity `calendar.commons_remote`.
The thermostat automation also requires the climate entities to be assigned
to the configured Home Assistant areas and the helper
`input_boolean.commons_hvac_test_mode`.

Install each YAML file according to your Home Assistant configuration:

- Add `sched_script.yaml` as an automation.
- Add `get_event_summary.yaml` as a script.
- Add `list_locations.yaml` as a script.

If you use YAML-managed automations or scripts, place the contents under the
appropriate configuration key or include them using your existing
`automation:` and `script:` configuration. Reload automations/scripts or
restart Home Assistant after updating the configuration:

```sh
docker restart homeassistant
```

### `src/halog.sh` — follow filtered Home Assistant logs

This command-line helper follows Docker logs for the Home Assistant container
and prints only Commons HVAC automation messages tagged `TEST MODE`,
`TRIGGERED`, `SETPOINT SUCCESS`, or `SETPOINT FAILED`. It removes
ANSI color codes and the automation thread prefix, and converts timestamps to
12-hour America/Chicago time with AM/PM.

Run it from the host system (ssh into cloud system):

```sh
. /usr/local/bin/halog.sh
```

By default, it reads the `homeassistant` Docker container. To use a differently
named container, pass its name as the first argument:

```sh
. /usr/local/bin/halog.sh my-home-assistant
```

Docker must be available and able to access the container; the script also
requires `python3`.

To view raw logs:

```sh
docker logs -f homeassistant  2>&1 
```

To trace the activity for a specific thermostat or area:

```sh
docker logs -f homeassistant  2>&1 | grep "climate.banquet"
```
