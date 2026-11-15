# LESSONS - auto-maintained by scripts/lessons.py

> Machine-owned. Do NOT hand-edit. Changes are overwritten on the next `lessons.py` write.
> Canonical state lives in `.specs/lessons.json`. Edit lessons only via the script.
> promote_threshold=2 distinct features · window_days=45 · quarantine_threshold=2

## Confirmed (load these at Specify/Design)

Corroborated across multiple features. Safe to apply as guidance.

### L-005 - State the exact HTTP status for every redirect in acceptance criteria so tests can assert it instead of accepting any 3xx
- signal: `spec_precision_gap` · recurrence: 2 feature(s) · scope: `spec` · harmful: 0
- features: authentication, imports
- evidence: AUTH-10, AUTH-11, AUTH-13, AUTH-14 redirect status unspecified (spec) (+1 more)
- last seen: 2026-09-26T18:43:35Z

### L-007 - Give every failure branch of a route in scope its own acceptance criterion with an exact outcome, not only the happy path
- signal: `spec_precision_gap` · recurrence: 2 feature(s) · scope: `spec` · harmful: 1
- features: authentication, categories
- evidence: R2-8 app/controllers/passwords_controller.rb:21; AUTH-13 mismatched confirmation unspecified (spec) (+1 more)
- last seen: 2026-09-27T00:46:25Z

### L-008 - Assert the owner of a created record with other users present before and after the session user, so a wrong-owner bug cannot pass when only one user exists
- signal: `surviving_mutant` · recurrence: 2 feature(s) · scope: `requests` · harmful: 0
- features: accounts, categories
- evidence: ACCT-02; A13/A13b app/controllers/accounts_controller.rb:13; spec/requests/accounts_spec.rb:46 (requests) (+1 more)
- last seen: 2026-09-26T17:29:40Z

### L-009 - State the exact text of every field error and flash notice in acceptance criteria so tests can assert it instead of only its presence
- signal: `spec_precision_gap` · recurrence: 2 feature(s) · scope: `spec` · harmful: 1
- features: accounts, categories
- evidence: ACCT-03, ACCT-05 error text; Assumptions notice text app/controllers/accounts_controller.rb:16,27,35 (spec) (+1 more)
- last seen: 2026-09-26T18:43:35Z

### L-010 - When an acceptance criterion orders by a text column, state whether the order is case-sensitive and which collation applies
- signal: `spec_precision_gap` · recurrence: 2 feature(s) · scope: `spec` · harmful: 0
- features: accounts, categories
- evidence: ACCT-06 app/models/account.rb:10 (spec) (+1 more)
- last seen: 2026-09-26T17:29:40Z

### L-017 - When an acceptance criterion displays a signed amount, state how a negative value is shown
- signal: `spec_precision_gap` · recurrence: 2 feature(s) · scope: `spec` · harmful: 0
- features: imports, categorization
- evidence: IMP-36 / app/services/importers/result.rb:6 (spec) (+1 more)
- last seen: 2026-09-27T00:46:25Z

## Candidates (under observation - do NOT load as guidance yet)

Seen once or not yet corroborated. Tracked, not trusted.

### L-030 - When an AC says pagination links preserve all active filters, assert every filter param and value in the next-page href, not a sample of them.
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `requests/pagination` · harmful: 0
- features: transaction_listing
- evidence: M24 / PAGE AC 4 / spec/requests/transactions_spec.rb:262 (requests/pagination)
- last seen: 2026-10-02T01:33:47Z

### L-031 - When a spec ignores invalid filter values, state whether an ignored value still counts as an active filter for empty-state messages.
- signal: `spec_precision_gap` · recurrence: 1 feature(s) · scope: `specs/filters` · harmful: 0
- features: transaction_listing
- evidence: SP-3 / FILT AC 16 vs AC 12 (specs/filters)
- last seen: 2026-10-02T01:33:48Z

### L-032 - Write asset ACs as checkable attributes (element, color, size) instead of visual phrases like same drawing or rounded corners.
- signal: `spec_precision_gap` · recurrence: 1 feature(s) · scope: `specs/assets` · harmful: 0
- features: transaction_listing
- evidence: SP-1 SP-2 / ICON AC 1 AC 3 (specs/assets)
- last seen: 2026-10-02T01:33:48Z

### L-033 - Pair every redirect_to assertion with have_http_status for the exact redirect status, since redirect_to accepts any 3xx
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `requests` · harmful: 0
- features: categorization_modal
- evidence: M14 app/controllers/transactions_controller.rb:44; spec/requests/transactions_spec.rb:738 (requests)
- last seen: 2026-10-03T02:16:38Z

### L-034 - Scope every Capybara find or click on a generic label to the feature's own container, because layout chrome like the sidebar can render a control with the same text
- signal: `gate_fail` · recurrence: 1 feature(s) · scope: `system` · harmful: 0
- features: report_filters
- evidence: spec/system/report_filter_spec.rb:30 (system)
- last seen: 2026-10-05T01:35:46Z

### L-035 - When the spec says how a negative amount appears in a chart tooltip or axis, include a negative value in the browser test and assert its signed text
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `system` · harmful: 0
- features: report_filters
- evidence: M24 app/javascript/controllers/chart_controller.js:19 (system)
- last seen: 2026-10-05T01:35:46Z

### L-036 - When an edge case says the behavior stays as today, cite the existing requirement id and restate its exact rule instead of paraphrasing it
- signal: `spec_precision_gap` · recurrence: 1 feature(s) · scope: `spec` · harmful: 0
- features: report_filters
- evidence: spec.md Edge Cases line 141 (SP1) (spec)
- last seen: 2026-10-05T01:35:46Z

### L-037 - When a tooltip or breakdown lists parts filtered by a nonzero rule, state whether each named part, including the parent's own share, is shown when it is zero
- signal: `spec_precision_gap` · recurrence: 1 feature(s) · scope: `spec` · harmful: 0
- features: report_filters
- evidence: RPTC-09 (SP2) (spec)
- last seen: 2026-10-05T01:35:46Z

### L-038 - When a fix rewrites a requirement to state an exact outcome, add an assertion for that exact value in the same fix, not only for the surrounding behavior
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `spec` · harmful: 0
- features: report_filters
- evidence: M26 app/services/report_history.rb:21 (spec)
- last seen: 2026-10-05T01:40:34Z

### L-039 - Test the boot-time wiring that reads environment variables and builds paths, not only the method it calls
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `engine` · harmful: 0
- features: telemetry
- evidence: E13, E15 engines/telemetry/lib/telemetry/engine.rb:9 (engine) (+1 more)
- last seen: 2026-10-22T14:28:20Z

### L-040 - Assert every path, mount and URL that links one service config to another, not only the values each file sets
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `config` · harmful: 0
- features: telemetry
- evidence: C3, C5, C6 config/telemetry/config.alloy:4,51 compose.yaml loki volumes (config) (+1 more)
- last seen: 2026-10-22T14:28:20Z

### L-041 - Assert every transformation a dashboard panel depends on, including joins, not only renames, sort and limit
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `dashboard` · harmful: 0
- features: telemetry
- evidence: C4 config/telemetry/grafana/dashboards/financial-control.json joinByField (dashboard)
- last seen: 2026-10-22T13:52:16Z

### L-042 - When an acceptance criterion limits log labels, state whether structured metadata counts as a label
- signal: `spec_precision_gap` · recurrence: 1 feature(s) · scope: `spec` · harmful: 0
- features: telemetry
- evidence: PIPE-06 (spec)
- last seen: 2026-10-22T13:52:16Z

### L-043 - When an acceptance criterion asks for a count per time unit on a chart, state the query step so no interval is skipped
- signal: `spec_precision_gap` · recurrence: 1 feature(s) · scope: `spec` · harmful: 0
- features: telemetry
- evidence: DASH-07 (spec) (+1 more)
- last seen: 2026-10-22T14:28:20Z

### L-044 - Assert each dashboard query's full expression, including its range window and query type, not only its prefix
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `dashboard` · harmful: 0
- features: telemetry
- evidence: N1, N2, N7, N8, N9 config/telemetry/grafana/dashboards/financial-control.json (round 2) (dashboard)
- last seen: 2026-10-22T14:28:20Z

### L-045 - Assert the panel display options a requirement depends on, such as one bar per row, not only the query
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `dashboard` · harmful: 0
- features: telemetry
- evidence: N3, N10 financial-control.json reduceOptions.values (round 2) (dashboard) (+1 more)
- last seen: 2026-10-22T15:03:57Z

### L-046 - When a requirement says a field is shown, assert it appears in the rendered output, not only that it is extracted
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `dashboard` · harmful: 0
- features: telemetry
- evidence: N4 financial-control.json:462 line_format (round 2) (dashboard)
- last seen: 2026-10-22T14:28:20Z

### L-047 - Assert the log pipeline takes each line's timestamp from the event, not from the time it is read
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `config` · harmful: 0
- features: telemetry
- evidence: N6 config/telemetry/config.alloy:37-40 stage.timestamp (round 2) (config)
- last seen: 2026-10-22T14:28:20Z

### L-048 - Assert how pipeline components connect, each targets and forward_to reference and the stage order, not only that each component exists
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `config` · harmful: 0
- features: telemetry
- evidence: validation.md R3,R4,R5 (config/telemetry/config.alloy:18-35) (config)
- last seen: 2026-10-22T14:46:21Z

### L-049 - Test an input format rule with one invalid value per rule it enforces, not one value that breaks several rules at once
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `engine` · harmful: 0
- features: telemetry
- evidence: validation.md R1,R2 (engines/telemetry/lib/telemetry.rb:7) (engine)
- last seen: 2026-10-22T14:46:21Z

### L-050 - Assert the panel-level datasource of every dashboard panel, not only the datasource of each query
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `dashboard` · harmful: 0
- features: telemetry
- evidence: validation.md R6 (financial-control.json:70) (dashboard)
- last seen: 2026-10-22T14:46:22Z

### L-051 - When a test boots the real app to check a file it writes, redirect the output away from directories the running stack reads
- signal: `ac_gap` · recurrence: 1 feature(s) · scope: `engine` · harmful: 0
- features: telemetry
- evidence: validation.md Fix 2 (spec/telemetry/telemetry_spec.rb:15-27) (engine)
- last seen: 2026-10-22T14:46:22Z

### L-052 - Assert every attribute of each log pipeline rule, or the whole config file, not only selected lines, so one changed attribute cannot drop a label unseen
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `config` · harmful: 0
- features: telemetry
- evidence: validation.md V2 config/telemetry/config.alloy:11 (PIPE-06) (config)
- last seen: 2026-10-22T15:03:57Z

### L-053 - Test an error path that must handle any exception with at least two unrelated exception classes, not one
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `engine` · harmful: 0
- features: telemetry
- evidence: validation.md V3 engines/telemetry/lib/telemetry/event_subscriber.rb:13 (TEL-12) (engine)
- last seen: 2026-10-22T15:03:57Z

### L-054 - Assert a service's environment with eq, not include, so an added setting that breaks a required behavior fails the test
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `config` · harmful: 0
- features: telemetry
- evidence: validation.md V4 compose.yaml:76 (PIPE-07) (config)
- last seen: 2026-10-22T15:03:57Z

### L-055 - When a requirement says a log shipper resends lines after its backend returns, check the shipper's retry limit with an outage longer than its default retry budget
- signal: `ac_gap` · recurrence: 1 feature(s) · scope: `config` · harmful: 0
- features: telemetry
- evidence: validation.md G1 PIPE-04 (config/telemetry/config.alloy:49-53 loki.write default retries) (config)
- last seen: 2026-10-22T15:41:06Z

### L-056 - When code ignores one validation error, trigger that exact error on the same model in the test, not a similar condition on another model
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `services` · harmful: 0
- features: import_format_ai
- evidence: validation.md G5; app/services/import_formats/generation.rb:85; spec/services/import_formats/generation_spec.rb:206 (services)
- last seen: 2026-11-15T14:43:35Z

### L-057 - Assert a size cut at its exact boundary, not within a tolerance band
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `services` · harmful: 0
- features: import_format_ai
- evidence: validation.md G10/G11; app/services/import_formats/generation.rb:165; spec/services/import_formats/generation_spec.rb:128 (services)
- last seen: 2026-11-15T14:43:35Z

### L-058 - When a retry must reuse the same client or session, test it through the default factory and assert the factory is called once, not only with an injected double
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `services` · harmful: 0
- features: import_format_ai
- evidence: validation.md G17; app/services/import_formats/generation.rb:116; spec/services/import_formats/generation_spec.rb:257 (services)
- last seen: 2026-11-15T14:43:35Z

### L-059 - Do not name Rails.event payload keys after filter_parameters entries such as token, because they are masked as FILTERED
- signal: `spec_deviation` · recurrence: 1 feature(s) · scope: `telemetry` · harmful: 0
- features: import_format_ai
- evidence: spec.md Assumptions IFA-32 SPEC_DEVIATION; app/services/import_formats/generation.rb:108 (telemetry)
- last seen: 2026-11-15T14:43:35Z

## Quarantined (failed when applied - ignore)

A confirmed lesson that recurred alongside failure. Kept for the maintainer to review.

_none_
