# Telemetry Validation

## Validation verdict: PASS ✅

**Date**: 2026-10-22 (round 6, the short final re-verification Daniel approved after the round-5 FAIL on G1)
**Spec**: `.specs/features/telemetry/spec.md`
**Diff range**: `cf69915..894c4f3` (branch `telemetry`). Round 6 scope is `795d7ec..894c4f3`: `894c4f3` "fix(telemetry): keep retrying while Loki is down"
**Verifier**: independent sub-agent (author ≠ verifier). The author's 7-minute live check was not relied on; the outage was reproduced independently

Round 5 failed only on G1/PIPE-04. Under the default `loki.write` retry budget, Alloy dropped a batch after about 6 minutes of Loki outage. Round 6 checks the fix:

- **Commit surface**: `git show --stat 894c4f3` lists exactly 4 files: `config/telemetry/config.alloy` (+4), `spec/fixtures/files/telemetry/config.alloy` (+4), `.specs/features/telemetry/spec.md` (+1 assumption row, `:56`) and `.specs/features/telemetry/design.md` (1 line, `:111`). Both config diffs are identical, and `diff`/`cmp` of the shipped file against the pinned copy are clean.
- **Semantics**: the Alloy v1.20 `loki.write` reference says that `max_backoff_retries` is the "Maximum number of retries. Set to `0` to retry indefinitely." (default `10`). It says that `max_backoff_period` is the "Maximum backoff time between retries." (default `"5m"`).
- **Independent reproduction**: the `vfy6-loki` (`grafana/loki:3.7.9`) and `vfy6-alloy` (`grafana/alloy:v1.20.1`) containers ran on the isolated network `vfy6-net`, with `config/telemetry/config.alloy` and `loki.yaml` mounted read-only from the real tree. Loki was stopped for 8 minutes. Every marked line arrived exactly once, nothing was dropped, and `no retries left` never appeared. Details are in PIPE-04 and under the Discrimination Sensor.
- **Gate**: 722/722, `pinned_config_spec.rb` included.
- **Sensor**: both new-line mutants were killed by `pinned_config_spec.rb:10`.

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1 Engine + EventSubscriber | ✅ Done | round 5: N1, N2, N7, N9, N10, N14–N17 and V3/V3b killed (untouched by `894c4f3`) |
| T2 ErrorSubscriber | ✅ Done | round 5: N3, N4, N8, N11, N12, N18, N19 killed; Q1 equivalent (untouched) |
| T3 Request context | ✅ Done | round 5: N5, N6, N13 killed (untouched) |
| T4 Loki/Alloy/Grafana compose | ✅ Done | V2, V4 killed (round 5); G1 fixed by `894c4f3`; M1, M2 killed (round 6); 8-min outage reproduced clean |
| T5 Dashboard | ✅ Done | round 5: V5–V7 killed (untouched) |

All 5 tasks are marked `[x]` in `tasks.md`; none is blocked.

---

## Spec-Anchored Acceptance Criteria

`F/` = `spec/fixtures/files/telemetry/`. The pin is `spec/telemetry/pinned_config_spec.rb:10-34`, which compares each shipped file to its copy with `eq` (`:11` config.alloy, `:15` loki.yaml, `:19-20` provisioning, `:24` dashboard, `:31-32` compose services plus TELEMETRY_SERVICE). For config ACs, the evidence is the pinned value checked against the spec, plus the pin assertion.

### P1: Engine (TEL)

| Criterion | Spec-defined outcome | `file:line` + assertion | Result |
| --------- | -------------------- | ----------------------- | ------ |
| TEL-01 one line per event to `log/telemetry/<service>.jsonl`, dir created, debug-only skipped | as stated | `spec/telemetry/telemetry_spec.rb:37-40` real dev boot: `eq("subscribed" => true, "service" => "boot_check", "path" => …"log/telemetry/boot_check.jsonl")`, `glob eq(before)`; `:50` `have_received(:start).with(service: "web", dir: Rails.root.join("log/telemetry"))`; `:88-89` `jobs.jsonl` `include("service" => "jobs", "name" => "demo.happened", …)`; `:112` `names eq(["demo.happened"])` with a `Rails.event.debug` line; `event_subscriber_spec.rb:28` `lines.size eq(2)` (append); `:64,68` dir created | ✅ PASS (N2, N9, N16 killed) |
| TEL-02 exactly 7 keys + `\n` | 7 keys | `event_subscriber_spec.rb:29-30` `all(end_with("}\n"))`; `keys eq(%w[timestamp service name payload context tags source_location])` | ✅ PASS |
| TEL-03 ISO 8601 UTC, 3 ms digits, `Z`; service | `2026-10-21T14:03:07.123Z`; `web` | `event_subscriber_spec.rb:36-37` `eq("2026-10-21T14:03:07.123Z")`, `eq("web")` | ✅ PASS (N1 killed) |
| TEL-04 name/payload/tags/source_location not renamed | as delivered | `event_subscriber_spec.rb:43-48` `eq(...)` per key; `:54` `include("source_location" => nil)` | ✅ PASS |
| TEL-05 `context.request_id` = `X-Request-Id` | equal | `spec/requests/telemetry_spec.rb:17,25` `eq(response.headers["X-Request-Id"])` | ✅ PASS (N6, N13 killed) |
| TEL-06 `user_id` with a session; key absent without | `user.id`; no key | `requests/telemetry_spec.rb:18,35` `eq(user.id)`; `:26` `not_to have_key("user_id")` | ✅ PASS (N5 killed) |
| TEL-07 error.reported payload, cleaned backtrace ≤ 20 | 6 fields as received | `spec/telemetry/error_subscriber_spec.rb:14-21` full `eq` of the 6 fields; `:37-39` `size eq(20)`, first/last; `:45` `eq([])` | ✅ PASS (N8, N11, N19 killed) |
| TEL-08 action exception → 1 line, `handled: false`, `"error"`, same request_id | as stated | `requests/telemetry_spec.rb:45-49` `size eq(1)`; `include(…"handled" => false, "severity" => "error")`; `request_id eq(...)`, `be_present` | ✅ PASS (N12 killed) |
| TEL-09 job exception → 1 line, `handled: false`, job_class, job_id | as stated | `spec/jobs/telemetry_job_errors_spec.rb:25-29` `size eq(1)`; `include("handled" => false, "job_class" => "TelemetryFailingJob", "job_id" => job.job_id)` | ✅ PASS (N3, N4, N18 killed) |
| TEL-10 `handled: true` → `"warning"` | true, warning | `error_subscriber_spec.rb:18-19` | ✅ PASS |
| TEL-11 absent/empty → nothing; invalid → nothing + 1 exact warn | as stated | `telemetry_spec.rb:62,66,67` for `nil`/`""`; `:74,78,79` for `Web`, `web-1`, `1web`: `be_nil`, `not_to exist`, `.with("Telemetry disabled: invalid TELEMETRY_SERVICE=#{service}").once`; `:56` no start in test | ✅ PASS (N7, N14 killed) |
| TEL-12 write failure: same outcome, exact error log, no error.reported | any exception | `spec/support/telemetry.rb:3-7` ENOSPC, EACCES, IOError; `telemetry_spec.rb:142,144,145` `not_to raise_error`, `reports be_empty`, `.with("Telemetry write failed: #{logged}").once`; `event_subscriber_spec.rb:89,91` | ✅ PASS (V3, V3b, N15 killed) |
| TEL-13 filtered keys → `"[FILTERED]"` | `"[FILTERED]"` | `event_subscriber_spec.rb:60` context `eq("request_id" => "abc-123", "email" => "[FILTERED]")`; `telemetry_spec.rb:98` payload `eq("password" => "[FILTERED]", "amount" => 1)` | ✅ PASS (N10 killed) |

### P1: Pipeline (PIPE): do the pinned copies encode the spec?

| Criterion | Spec-defined outcome | Pinned value (`F/file:line`) + assertion | Result |
| --------- | -------------------- | ---------------------------------------- | ------ |
| PIPE-01 loki/alloy/grafana up; Grafana on `${GRAFANA_PORT:-3001}:3000`; web/jobs TELEMETRY_SERVICE | as stated, exact tags | `F/compose.yaml:4,11,21` images `grafana/loki:3.7.9`, `grafana/alloy:v1.20.1`, `grafana/grafana:13.2.4`; `:27-28` only Grafana has `ports`; `:35-37` `web: web`, `jobs: jobs`; `pinned_config_spec.rb:31-32` `eq` | ✅ PASS. Live: 6 services running |
| PIPE-02 datasource `Loki`, uid `loki`, default, → `loki` | as stated | `F/grafana-datasources.yaml:4-9` `name: Loki`, `uid: loki`, `type: loki`, `url: http://loki:3100`, `isDefault: true`; `pinned_config_spec.rb:19` | ✅ PASS. Live `/api/datasources/uid/loki` matches |
| PIPE-03 Alloy resumes each file from the persisted position | positions in a volume | `F/compose.yaml:12` `--storage.path=/var/lib/alloy/data`, `:16` `alloy_data:/var/lib/alloy/data`; `F/config.alloy:3-5,17-20` file source over `/var/log/app/telemetry/*.jsonl` with mount `F/compose.yaml:15` `./log:/var/log/app:ro`; `pinned_config_spec.rb:11,31` | ✅ PASS (config) + author live check (T4) |
| PIPE-04 Loki down → web/jobs keep answering; Alloy resends the lines when Loki is back | every line resent, no time limit (assumption row `spec.md:56`: unlimited retries, at most 30 s apart) | `F/config.alloy:49-57` `loki.write "local" { endpoint { url = …; max_backoff_retries = 0; max_backoff_period = "30s" } }`, byte-identical to `config/telemetry/config.alloy` (`cmp` clean); `pinned_config_spec.rb:11` `expect(config("config.alloy").read).to eq(fixture("config.alloy").read)`. Alloy v1.20 docs (`loki.write`, endpoint block): `max_backoff_retries` "Maximum number of retries. Set to `0` to retry indefinitely." (default 10); `max_backoff_period` "Maximum backoff time between retries." (default `"5m"`) | ✅ PASS (G1 closed). The app never talks to Loki, so web/jobs keep answering. Round 6 throwaway run, unmodified shipped configs, **8-min outage** (18:03:29–18:11:29 UTC): lines `demo.down_early` (+5 s), `demo.down_30s` (+30 s) and `demo.down_late` (+7m30s) each counted **exactly 1** in Loki 29 s after the restart and still 1 at +90 s; `demo.before`/`unparsed` also 1 each. Alloy logged no `no retries left` (0 matches) and no `loki.write` warning or error. Alloy metrics: `loki_write_batch_retries_total` 25, `loki_write_dropped_entries_total` 0 for every reason, `loki_write_sent_entries_total` 5. Mutants M1/M2 below are killed by the pin |
| PIPE-05 non-JSON → `service` = file name, `name="unparsed"` | as stated | `F/config.alloy:28-31` template `{{ if .Value }}{{ .Value }}{{ else }}unparsed{{ end }}` before `:33-35` `stage.labels {name}`; `:10-14` relabel from `__path__`; `pinned_config_spec.rb:11` | ✅ PASS. Throwaway pair (this round): `{name="unparsed", service="web"}` |
| PIPE-06 index labels exactly `service`, `name` | `/labels` = service, name | `F/config.alloy:11-13` `source_labels = ["__path__"]`, `regex = ".*/([^/]+)\\.jsonl"`, `target_label = "service"`; `:33-35` labels `name` only; `:42-44` `label_drop ["filename"]`; `F/loki.yaml:31` `discover_service_name: []`; `pinned_config_spec.rb:11,15` | ✅ PASS (V2 killed). Live `/labels?start=-24h` = `["name","service"]`; the throwaway series carry only `detected_level` as extra metadata (allowed) |
| PIPE-07 anonymous Viewer; admin/admin edits | as stated | `F/compose.yaml:23-26` exactly `GF_AUTH_ANONYMOUS_ENABLED: "true"`, `GF_AUTH_ANONYMOUS_ORG_ROLE: Viewer`, `GF_SECURITY_ADMIN_USER: admin`, `GF_SECURITY_ADMIN_PASSWORD: admin`; `pinned_config_spec.rb:31` `eq` | ✅ PASS (V4 killed). Live: anonymous `meta.canEdit false`; `POST /login` admin/admin 200; admin `canEdit true, canSave true`, role `Admin` |

### P1: Dashboard (DASH): pinned `F/financial-control.json` against the spec (pin: `pinned_config_spec.rb:24` `eq`)

| Criterion | Spec-defined outcome | Pinned value (`F/financial-control.json:line`) | Result |
| --------- | -------------------- | ---------------------------------------------- | ------ |
| DASH-01 provisioned from a repo JSON, uid, now-24h..now, 30s | as stated | `:2` uid `financial-control`, `:3` title, `:11` `30s`, `:13-14` `now-24h`..`now`; provider `F/grafana-dashboards.yaml:5,9` file at `/var/lib/grafana/dashboards`, mounted at `F/compose.yaml:31` | ✅ PASS. Live: anonymous `GET /api/dashboards/uid/financial-control` → `provisioned: true`, same time/refresh |
| DASH-02 three rows in order | Desempenho, Mais acessadas, Exceções | `:19-20`, `:226-227`, `:394-395`; panels 2–4, 6–8, 10–11 between them | ✅ PASS (also `dashboard_config_spec.rb:28,32-41`) |
| DASH-03 p50 and p95 of `duration_ms` per `<controller>#<action>` | 0.5 and 0.95 by route | `:46-47` `quantile_over_time(0.5, … label_format route="{{.payload_controller}}#{{.payload_action}}" | unwrap payload_duration_ms … [$__interval]) by (route)`, legend `{{route}} p50`; `:56-57` 0.95, `{{route}} p95` | ✅ PASS (V6 killed) |
| DASH-04 top 10 by p95, descending, columns Ação, p95 (ms), Requisições, DB médio (ms) | as stated | `:83` `topk(10, quantile_over_time(0.95, … [$__range]) by (route))` + count + `avg_over_time(… unwrap payload_db_runtime …)`; `:115` inner join on route; `:122-127` excludes only `Time*`; `:134-138` renames; `:148` sort p95 desc; `:156` limit 10. `db_runtime` is always numeric (`activerecord …/controller_runtime.rb:63` `(db_runtime \|\| 0) + …`), so the inner join drops no action | ✅ PASS (V5 killed) |
| DASH-05 p95 of `duration` of `active_job.completed` per job_class | as stated | `:207` `quantile_over_time(0.95, {service="jobs", name="active_job.completed"} | json | unwrap payload_duration … [$__interval]) by (payload_job_class)`. `service="jobs"` is complete: dev uses `:solid_queue` (`config/environments/development.rb:80`), and the app only calls `perform_later` | ✅ PASS |
| DASH-06 top 10 by count, descending | as stated | `:266` `sort_desc(topk(10, sum by (route) (count_over_time(… [$__range]))))`; `:248` one bar per row; `:289` sort desc | ✅ PASS |
| DASH-07 average requests per minute per interval, nothing skipped | `rate` × 60 over `$__interval` | `:316` `sum(rate(… [$__interval])) * 60`; `:301` `reqpm`; `:321` min interval `1m` | ✅ PASS |
| DASH-08 counts in 2xx..5xx, four bars always | as stated | `:364` `label_format status_class="{{ substr 0 1 .payload_status }}xx" [$__range]` `or label_replace(vector(0), "status_class", "2xx"…"5xx")`; `:344` one bar per row | ✅ PASS |
| DASH-09 count per exception_class and handled per interval | as stated | `:428` `sum by (payload_exception_class, payload_handled) (count_over_time({name="error.reported"} | json [$__interval]))` | ✅ PASS |
| DASH-10 latest error.reported, newest first, 6 fields | as stated | `:451` `Descending`; `:453` `dedupStrategy none`; `:462` json extracts plus `line_format` showing exception_class, message, request_id, job_id, user_id and backtrace | ✅ PASS (V7 killed) |
| DASH-11 only `service`/`name` selectors | as stated | every `expr` selector uses only `service`/`name` (`:46,56,83,207,266,316,364,428,462`); every panel/target datasource `{"type":"loki","uid":"loki"}`; also `dashboard_config_spec.rb:136-141` | ✅ PASS |
| DASH-12 empty range → empty panels, no error; Status HTTP 0×4 | as stated | `:364` four `vector(0)` fallbacks; the other queries are plain range/instant queries | ✅ PASS (queries unchanged since the round-3 live check over an empty range; full text pinned) |

**Status**: ✅ All ACs covered. 32/32 ACs match the spec outcome (PIPE-04 closed in round 6; the other 31 are carried forward from round 5, and their evidence was unchanged by `894c4f3`, which touches only `config.alloy`, its pinned copy, `spec.md:56` and `design.md:111`). No spec-precision gaps.

---

## Discrimination Sensor

### Round 6 (new lines in `894c4f3`)

Scratch: `git worktree add --detach <scratchpad>/wt HEAD`. Each mutant was applied with `sed`. Its single-line edit was confirmed with `git diff --stat`, and the tree was reset with `git checkout -- .`. Tests: `docker compose run --rm -T -e RAILS_ENV=test -v <wt>:/app web bundle exec rspec spec/telemetry/pinned_config_spec.rb`. Control (unmutated worktree): 5 examples, 0 failures.

| Mutation | File:line | Description (AC outcome changed) | Killed? |
| -------- | --------- | -------------------------------- | ------- |
| M1 | `config/telemetry/config.alloy:54` | remove `max_backoff_retries = 0` (PIPE-04: back to the 10-retry default, so a long outage drops lines as in G1) | ✅ Killed. 5 examples, 1 failure: `rspec ./spec/telemetry/pinned_config_spec.rb:10` "keeps config.alloy exactly as reviewed" |
| M2 | `config/telemetry/config.alloy:54` | `max_backoff_retries = 0` → `10` (PIPE-04: finite budget) | ✅ Killed. 5 examples, 1 failure: `pinned_config_spec.rb:10` |

Live reproduction of PIPE-04 with the unmodified shipped configs (throwaway `vfy6-*`; the compose stack was not touched). Timeline, UTC:

- **18:03:23**: `demo.before` and one non-JSON line were written to the throwaway `web.jsonl`. Both were indexed by 18:03:28, as `{name="demo.before"}` and `{name="unparsed"}` with `service="web"`.
- **18:03:29**: `docker stop vfy6-loki`.
- **18:03:34**: `demo.down_early` was written (+5 s).
- **18:03:59**: `demo.down_30s` was written (+30 s).
- **18:10:59**: `demo.down_late` was written (+7m30s).
- **18:11:29**: `docker start vfy6-loki`, after an outage of 8m00s, above the round-5 drop point of ~5m55s.
- **18:11:58**: `query_range {service="web"}` over the last hour returned 1 line each for `demo.before`, `demo.down_early`, `demo.down_30s`, `demo.down_late` and `unparsed`.
- **18:12:59**: the same counts held, so no line was duplicated.
- **Alloy logs**: `grep -c 'no retries left'` returned 0, and there was no `level=error|warn` line from `loki.write`.
- **Alloy `/metrics`**: `loki_write_batch_retries_total` was 25 and `loki_write_request_duration_seconds_count{status_code="-1"}` was 25, with 3 requests returning `204`. `loki_write_dropped_entries_total` was 0 for every reason, and `loki_write_sent_entries_total` was 5.

25 retries in 8 minutes is consistent with the 30 s cap. The default 5 m cap would allow only about 10.

### Round 5 (carried forward; the engine, app and dashboard code is unchanged by `894c4f3`)

Scratch: `git worktree add --detach <scratchpad>/wt HEAD`. A script applies each mutant and refuses unless the edit occurs exactly once. After each run, the runner prints `git diff --stat` and resets with `git checkout -- .`. Tests: `docker compose run --rm -T -e RAILS_ENV=test -v <wt>:/app web bundle exec rspec spec/telemetry spec/requests/telemetry_spec.rb spec/jobs/telemetry_job_errors_spec.rb`. Control (unmutated worktree): 71 examples, 0 failures.

| Mutation | File:line | Description (AC outcome changed) | Killed? |
| -------- | --------- | -------------------------------- | ------- |
| V2 (re-run) | `config/telemetry/config.alloy:11` | `source_labels` `__path__` → `__address__` (PIPE-06) | ✅ Killed (`pinned_config_spec.rb:10`) |
| V3 (re-run) | `engines/telemetry/lib/telemetry/event_subscriber.rb:13` | `rescue StandardError` → `rescue Errno::ENOSPC` (TEL-12) | ✅ Killed (4 examples: EACCES, IOError) |
| V3b | `event_subscriber.rb:13` | `rescue StandardError` → `rescue SystemCallError` (TEL-12: IOError escapes) | ✅ Killed (2 examples: IOError) |
| V4 (re-run) | `compose.yaml:76` | add `GF_AUTH_DISABLE_LOGIN_FORM: "true"` (PIPE-07) | ✅ Killed (`pinned_config_spec.rb:27`) |
| V5 (re-run) | `financial-control.json:122` | `excludeByName` + `"Value #B": true` (DASH-04) | ✅ Killed (`pinned_config_spec.rb:23`) |
| V6 (re-run) | `financial-control.json:57` | legend `{{route}} p95` → `p50` (DASH-03) | ✅ Killed (`pinned_config_spec.rb:23`) |
| V7 (re-run) | `financial-control.json:453` | `dedupStrategy` `none` → `signature` (DASH-10) | ✅ Killed (`pinned_config_spec.rb:23`) |
| N1 | `event_subscriber.rb:20` | drop `.utc` (TEL-03: `+00:00` instead of `Z`) | ✅ Killed (`event_subscriber_spec.rb:33`) |
| N2 | `event_subscriber.rb:33` | `File.open(@path, "a")` → `"w"` (TEL-01: overwrite instead of append) | ✅ Killed (8 examples) |
| N3 | `error_subscriber.rb:24` | `job.job_id` → `job.provider_job_id` (TEL-09) | ✅ Killed (`telemetry_job_errors_spec.rb:19`) |
| N4 | `error_subscriber.rb:6` | `context[:job]` → `context[:active_job]` (TEL-09: no job fields) | ✅ Killed (`telemetry_job_errors_spec.rb:19`) |
| N5 | `app/models/current.rb:7` | `value.user_id` → `value.id` (TEL-06: session id) | ✅ Killed (`requests/telemetry_spec.rb:10,29`) |
| N6 | `request_context.rb:8` | `env["action_dispatch.request_id"]` → `env["HTTP_X_REQUEST_ID"]` (TEL-05) | ✅ Killed (3 examples) |
| N7 | `telemetry.rb:17` | `service.blank?` → `service.nil?` (TEL-11: `""` warns) | ✅ Killed (`telemetry_spec.rb[1:4]`) |
| N8 | `error_subscriber.rb:3` | `BACKTRACE_LIMIT` 20 → 21 (TEL-07) | ✅ Killed (`error_subscriber_spec.rb:30`) |
| N9 | `telemetry.rb:22` | remove `Rails.event.debug_mode = false` (TEL-01: debug events written) | ✅ Killed (`telemetry_spec.rb:105`) |
| N10 | `event_subscriber.rb:24` | context not filtered (TEL-13) | ✅ Killed (`event_subscriber_spec.rb:57`) |
| N11 | `error_subscriber.rb:14` | `.first(20)` → `.last(20)` (TEL-07: wrong frames) | ✅ Killed (`error_subscriber_spec.rb:30`) |
| N12 | `error_subscriber.rb:16` | severity always `"warning"` (TEL-08) | ✅ Killed (`error_subscriber_spec.rb:24`, `requests/telemetry_spec.rb:38`) |
| N13 | `request_context.rb:8-9` | set request_id after `@app.call` (TEL-05/08: nil on the request's events) | ✅ Killed (3 examples) |
| N14 | `telemetry.rb:29` | `logger.warn` → `logger.info` (TEL-11) | ✅ Killed (3 examples) |
| N15 | `event_subscriber.rb:14` | `logger.error` → `logger.warn` (TEL-12) | ✅ Killed (6 examples) |
| N16 | `telemetry.rb:13` | `unless rails_env.test?` → `unless rails_env.development?` (TEL-01 off in dev; on in test) | ✅ Killed (7 examples) |
| N17 | `telemetry.rb:37` | `stop` does not restore debug mode (assumption row "restaura no stop") | ✅ Killed (`telemetry_spec.rb:115`) |
| N18 | `error_subscriber.rb:24` | `job.class.name` → `job.class.superclass.name` (TEL-09) | ✅ Killed (`telemetry_job_errors_spec.rb:19`) |
| N19 | `error_subscriber.rb:17` | drop `source` (TEL-07) | ✅ Killed (`error_subscriber_spec.rb:10,24`) |
| Q2 | `telemetry.rb:36` | `stop` keeps the error subscriber (TEL-08/09: duplicate lines after restart) | ✅ Killed (3 examples) |
| Q1 | `error_subscriber.rb:16` | `severity.to_s` → `severity` | ⚪ Equivalent: `ActiveSupport::JSON` writes the Symbol `:warning` as `"warning"`, so the line is byte-identical |

**Sensor depth**: lightweight for round 6 (2 mutants on the only changed lines), on top of round 5's expanded run (27 non-equivalent + 1 equivalent)
**Result**: round 6 killed 2/2. Cumulatively, 29/29 non-equivalent mutants were killed, with 1 equivalent (Q1) and no survivors. PASS ✅

Isolation:

- `vfy6-loki` and `vfy6-alloy` were removed with `rm -f -v`.
- The volumes `vfy6-loki-data` and `vfy6-alloy-data`, and the network `vfy6-net`, were removed.
- `git worktree remove --force` and `prune` ran, and `git worktree list` shows only the main tree.
- All 6 compose services (`alloy`, `db`, `grafana`, `jobs`, `loki`, `web`) are still running.
- `git status --porcelain` matches the baseline, apart from this report.
- `log/telemetry/` still holds only `jobs.jsonl` (10:47) and `web.jsonl` (12:50), the same before and after the full suite.

---

## Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code | ✅ `894c4f3` is +4 config lines (one comment, two attributes, one blank line) |
| Surgical changes | ✅ 4 files: config, its pinned copy, 1 spec assumption row and 1 design line |
| No scope creep | ✅ |
| Matches patterns | ✅ the comment style matches the rest of `config.alloy`; rubocop and brakeman are clean per round 5, and no Ruby changed since |
| Spec-anchored outcome check | ✅ every pinned value, PIPE-04 included, matches the spec and assumption row `spec.md:56` |
| Per-layer Coverage Expectation met | ✅ unchanged from round 5. The retry attributes are pinned in full by `pinned_config_spec.rb:10-12` |
| Every test maps to a spec requirement | ✅ |
| Documented guidelines followed: `tasks.md` matrix; assumption rows `spec.md:56` (retry) and "a suíte não pode escrever em `log/telemetry/`" | ✅ |

---

## Edge Cases

- [x] web and jobs write only to their own files: `telemetry_spec.rb:83-90`; live `web.jsonl`, `jobs.jsonl`
- [x] a deleted `.jsonl` is recreated: `event_subscriber_spec.rb:71-78`
- [x] console/rake without `TELEMETRY_SERVICE` writes nothing: `telemetry_spec.rb:60-69`, `:53-57`
- [x] Loki down for longer than the old ~6-minute threshold: every line is delivered once after the restart (round 6 reproduction, 8 min)

---

## Gate Check

- **Gate command**: `docker compose run --rm -e RAILS_ENV=test web bundle exec rspec` (run with `-T`). Rubocop and brakeman were green in round 5, and `894c4f3` changes no Ruby
- **Result**: 722 examples, 0 failures, 0 pending (finished in 1 minute 29.31 seconds), with `spec/telemetry/pinned_config_spec.rb` included
- **Test count before feature**: 651
- **Test count after feature**: 722
- **Delta**: +71 (unchanged from round 5; `894c4f3` adds no tests and none were removed)
- **Skipped tests**: none
- **Failures**: none

---

## Fix Plans

None. G1 (round 5, Fix 1) was closed by `894c4f3` via option (a), "retry without limit", which Daniel chose and recorded in `spec.md:56`.

---

## Requirement Traceability Update (recommended; spec.md not edited by the Verifier)

| Requirement | Previous Status | New Status |
| ----------- | --------------- | ---------- |
| TEL-01..13 | Implementing | ✅ Verified |
| PIPE-01..07 | Implementing (PIPE-04 ❌ Needs Fix in round 5) | ✅ Verified |
| DASH-01..12 | Implementing | ✅ Verified |

---

## Summary

**Overall**: ✅ Ready

**Spec-anchored check**: 32/32 ACs match the spec outcome; 0 spec-precision gaps
**Sensor**: 2/2 round-6 mutants killed (M1, M2); 29/29 non-equivalent cumulatively, 1 equivalent
**Gate**: 722/722

**What works**: the round-5 engine, app and dashboard evidence stands. Alloy now keeps retrying through a long Loki outage. In the 8-minute test with the shipped configs, the lines written at +5 s, +30 s and +7m30s each arrived exactly once, nothing was dropped, and the pin kills any change to the retry attributes.

**Issues found**: none

**Next steps**: mark TEL, PIPE and DASH Verified in `spec.md` and close the feature. Note for operators: with unlimited retries, Alloy holds the batch it is retrying in memory and the file position waits, so a Loki outage delays lines and does not lose them. This is the intended behaviour under `spec.md:56`.
