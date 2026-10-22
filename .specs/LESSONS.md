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

### L-001 - Give every page named in a multi-target edge case its own request spec example, not just the first one listed
- signal: `ac_gap` · recurrence: 1 feature(s) · scope: `requests` · harmful: 0
- features: authentication
- evidence: spec.md Edge Cases /session/new; M21 (requests)
- last seen: 2026-09-26T01:20:29Z

### L-002 - When an AC specifies an HTTP status for a validation error, assert it in a request spec even if the model spec already covers the validation
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `requests` · harmful: 0
- features: authentication
- evidence: AUTH-15; M26 app/controllers/registrations_controller.rb:9 (requests)
- last seen: 2026-09-26T01:20:29Z

### L-003 - Test rate limits on both the count and the time window by traveling past the window and asserting the request is accepted again
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `rate-limit` · harmful: 0
- features: authentication
- evidence: AUTH-10; M5 app/controllers/sessions_controller.rb:3 (rate-limit)
- last seen: 2026-09-26T01:20:29Z

### L-004 - Run negative side-effect tests with other records present so a wrong-recipient or wrong-record bug cannot pass on an empty table
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `requests` · harmful: 0
- features: authentication
- evidence: AUTH-12; M16 spec/requests/passwords_spec.rb:39 (requests)
- last seen: 2026-09-26T01:20:29Z

### L-006 - Test a time window from both sides: still refused just before it ends and accepted again just after
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `rate-limit` · harmful: 0
- features: authentication
- evidence: AUTH-10; N11 app/controllers/sessions_controller.rb:3 (rate-limit)
- last seen: 2026-09-26T01:25:16Z

### L-011 - Assert that a view uses a shared component by its observable marker or exact component class, not only by the element type it renders
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `views` · harmful: 0
- features: layout
- evidence: LAY-13, LAY-14, LAY-11; M20/M21/M22 app/views/accounts/index.html.erb:18-28; M27 app/views/sessions/new.html.erb:7 (views)
- last seen: 2026-09-26T02:53:42Z

### L-012 - Unit-test helper branches that no current route reaches, such as defaults, instead of relying on request specs
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `helpers` · harmful: 0
- features: layout
- evidence: LAY-07; M12 app/helpers/application_helper.rb:8 (helpers)
- last seen: 2026-09-26T02:53:42Z

### L-013 - When an acceptance criterion requires a shared component, name the observable marker that identifies it in the rendered HTML
- signal: `spec_precision_gap` · recurrence: 1 feature(s) · scope: `spec` · harmful: 0
- features: layout
- evidence: LAY-11, LAY-13, LAY-14 component usage not observable (spec) (spec)
- last seen: 2026-09-26T02:53:42Z

### L-014 - Assert the visible labels of select options, not only that the select field exists
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `views` · harmful: 0
- features: categories
- evidence: M21 app/models/category.rb:15; spec/requests/categories_spec.rb:125 (views)
- last seen: 2026-09-26T17:29:40Z

### L-015 - Test every branch of a view conditional, including action links shown only when the list has records
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `views` · harmful: 0
- features: categories
- evidence: R3 app/views/categories/index.html.erb:6; spec/requests/categories_spec.rb:9 (views)
- last seen: 2026-09-26T17:35:04Z

### L-016 - When an acceptance criterion lists the only allowed state transitions, test every forbidden transition from every source state, not a sample
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `models` · harmful: 0
- features: imports
- evidence: M42-M45 / IMP-14 / spec/models/import_spec.rb:58-81 (models)
- last seen: 2026-09-26T18:43:35Z

### L-018 - Test a re-run acceptance criterion by running the real flow twice on the same input, not by pre-seeding rows through factories, so guards that depend on the previous run's final state are exercised
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `services` · harmful: 0
- features: imports
- evidence: R1-11 app/services/imports/process.rb:47 / IMP-24 / spec/services/imports/process_spec.rb:50-66 (services)
- last seen: 2026-09-26T18:53:46Z

### L-019 - When an acceptance criterion says before or after a date, add a test with the value exactly equal to that date
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `parsers` · harmful: 0
- features: imports
- evidence: R1-05 app/services/importers/nubank_card.rb:59 / IMP-21 / spec/services/importers/nubank_card_spec.rb:30-35 (parsers)
- last seen: 2026-09-26T18:53:46Z

### L-020 - Assert the rendered content inside a Turbo Stream replace or update template, not only that a stream with that action and target exists
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `requests` · harmful: 0
- features: categorization
- evidence: M30 app/views/transactions/update.turbo_stream.erb:6 (requests)
- last seen: 2026-09-27T00:46:25Z

### L-021 - Give every clause of a compound acceptance criterion its own assertion, not only the first clause
- signal: `ac_gap` · recurrence: 1 feature(s) · scope: `requests` · harmful: 0
- features: categorization
- evidence: CATZ-23 M29 app/services/category_rule_creation.rb:26 (requests)
- last seen: 2026-09-27T00:46:25Z

### L-022 - Test a service's atomicity by forcing a failure after its first write and asserting that every write was rolled back
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `services` · harmful: 0
- features: categorization
- evidence: M12 app/services/category_rule_creation.rb:13 (services)
- last seen: 2026-09-27T00:46:25Z

### L-023 - Test the non-Turbo HTML fallback of every Turbo Stream action that a task defines, including its redirect status
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `requests` · harmful: 0
- features: categorization
- evidence: M31 app/controllers/transactions_controller.rb:18 (requests)
- last seen: 2026-09-27T00:46:25Z

### L-024 - When an acceptance criterion links to a page that a later slice builds, state the exact URL the link uses until that page exists
- signal: `spec_precision_gap` · recurrence: 1 feature(s) · scope: `spec` · harmful: 0
- features: categorization
- evidence: CATZ-02 spec/requests/transactions_spec.rb:49 (spec)
- last seen: 2026-09-27T00:46:25Z

### L-025 - When an acceptance criterion picks the latest or most recent dated record, state whether dates after today count
- signal: `spec_precision_gap` · recurrence: 1 feature(s) · scope: `spec` · harmful: 0
- features: reports
- evidence: validation.md G1 / REP-01 app/services/monthly_report.rb:12 (spec)
- last seen: 2026-09-27T01:26:07Z

### L-026 - When an acceptance criterion includes rows that have an amount, state whether a net zero amount counts as having one
- signal: `spec_precision_gap` · recurrence: 1 feature(s) · scope: `spec` · harmful: 0
- features: reports
- evidence: validation.md G2 / REP-13 app/services/report_history.rb:27 (spec)
- last seen: 2026-09-27T01:26:07Z

### L-027 - When a spec requires that duplicate/identical records are both kept without deduplication, add a test that feeds two byte-identical inputs through the code path and asserts both survive - a single-row test of the related field (e.g. external_id is nil) does not cover the no-dedup guarantee.
- signal: `ac_gap` · recurrence: 1 feature(s) · scope: `importers` · harmful: 0
- features: import_formats
- evidence: FMT-48 (importers)
- last seen: 2026-09-29T12:34:42Z

### L-028 - For every validation shared between create and update actions, write one request spec per action proving the HTTP-level outcome (status + unchanged record) - a model-level unit test alone does not evidence the controller's behavior.
- signal: `ac_gap` · recurrence: 1 feature(s) · scope: `routes` · harmful: 0
- features: subcategories
- evidence: SUB-03 (routes)
- last seen: 2026-09-29T18:34:56Z

### L-029 - When a cross-user 404 scoping pattern (Current.user.assoc.find) is reused across multiple controller actions, add a request spec for the 404 case on every action that reuses it, not only the first action it was introduced on.
- signal: `ac_gap` · recurrence: 1 feature(s) · scope: `routes` · harmful: 0
- features: subcategories
- evidence: SUB-28 (routes)
- last seen: 2026-09-29T18:35:00Z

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

## Quarantined (failed when applied - ignore)

A confirmed lesson that recurred alongside failure. Kept for the maintainer to review.

_none_
