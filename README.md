# Home Assistant scripts

This repository contains two Home Assistant YAML configurations for events
listed on `calendar.commons_remote` at The Commons.

## Files

### `src/sched_script.yaml` — thermostat pre-conditioning automation

This automation adjusts climate entities in Home Assistant areas associated
with calendar meetings. In this automation, an event's **start** means the
meeting start time (when pre-conditioning runs, 30 minutes beforehand); its
**end** means the meeting end time (when the reset is considered):

- **30 minutes before a meeting starts:** sets the event setpoints to 70°F heat
  and 73°F cool.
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
persistent notification.

#### Setpoint values

The four setpoints are currently hardcoded in the `variables` section of
`src/sched_script.yaml`:

| Variable | Current value | Used when |
| --- | ---: | --- |
| `event_heat` | 70°F | An event is starting |
| `event_cool` | 73°F | An event is starting  |
| `default_heat` | 65°F | An event ends and its area can be reset |
| `default_cool` | 78°F | An event ends and its area can be reset |

These are not read from the calendar or another Home Assistant helper. To
change the temperatures, edit the corresponding values in that YAML file.
`event_heat` and `default_heat` set the thermostats' low (heating) targets;
`event_cool` and `default_cool` set their high (cooling) targets. The values
are in Fahrenheit.

#### Test mode

The `input_boolean.commons_hvac_test_mode` helper is a safety switch for the
thermostat automation:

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

Test mode does not trigger the automation by itself. To test manually, fire
the `test_commons_hvac` event in Home Assistant's Developer Tools with event
data such as:

```yaml
location: "The Commons - Hybrid"
summary: "Manual HVAC test"
start: "2026-12-01T10:00:00-05:00"
end: "2026-12-01T11:00:00-05:00"
```

`location` determines the areas to process. The other fields are used in logs;
`summary`, `start`, and `end` have defaults if omitted. With test mode on, this
event exercises the automation and logs the intended changes without setting
the thermostats.

### `src/get_event_summary.yaml` — calendar event summary

This script fetches events from `calendar.commons_remote` for the next 24 hours,
starting today, then keeps events whose location begins with `The Commons`
(case-insensitive). It creates a persistent notification titled
**The Commons - Upcoming Events** with each matching event's summary, time,
location, and description when present. It also fires the
`update_calendar_summary` Home Assistant event with the filtered list in its
`events` field. If there are no matches, the notification says so.

## Home Assistant setup

Both YAML files refer to the calendar entity `calendar.commons_remote`.
The thermostat automation also requires the climate entities to be assigned
to the configured Home Assistant areas and the helper
`input_boolean.commons_hvac_test_mode`.

Install each YAML file according to your Home Assistant configuration:

- Add `sched_script.yaml` as an automation.
- Add `get_event_summary.yaml` as a script.

If you use YAML-managed automations or scripts, place the contents under the
appropriate configuration key or include them using your existing
`automation:` and `script:` configuration. Reload automations/scripts or
restart Home Assistant after updating the configuration.
