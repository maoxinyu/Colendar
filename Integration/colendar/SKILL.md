---
name: colendar
description: Use on this Mac when a Codex or dots task produces a concrete action item for the user, or when the user wants to inspect their schedule or open reminders.
---
When the user asks for a reminder (提醒我, 提醒事项), use create_reminder only. Pass title, stable task_id, optional notes and optional due (ISO 8601 with timezone). A timed reminder sets an alarm. Omit due for an undated reminder. Use list_reminders with {} to read all incomplete reminders including overdue and undated items. Never duplicate a reminder as a calendar event unless asked. If the current session lacks these new tools use the --call fallback below.

When you create another actionable task for the user, record it immediately with the Colendar create_task tool. Do this as part of creating the task without waiting for a separate calendar request. Use a stable task_id for retries. Use the person's intended time and timezone. Omit start for an unscheduled task. Keep speculative suggestions and internal execution steps out of the calendar.

For agenda questions, use list_agenda with an explicit start and end. Results include open reminders without a due date. Report partial permission coverage accurately.

On a connected Mac, prefer the registered Colendar MCP tools. If the host exposes local commands only, run the Colendar bundle executable with --call and the tool name, passing one JSON arguments object on stdin. The app returns JSON on stdout and errors on stderr. Locate the bundle with mdfind or read the executable path from the registered colendar MCP configuration. A cloud-only session needs access to the connected Mac to use these tools.
