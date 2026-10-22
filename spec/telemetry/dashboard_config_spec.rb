require "rails_helper"

RSpec.describe "Financial Control dashboard config" do
  let(:dashboard) { JSON.parse(Rails.root.join("config/telemetry/grafana/dashboards/financial-control.json").read) }
  let(:panels) { dashboard.fetch("panels") }
  let(:targets) { panels.flat_map { it.fetch("targets", []) } }

  def panel(title) = panels.find { it["title"] == title }

  # Panels in order, each paired with the title of the row above it.
  def panels_by_row
    row = nil
    panels.each_with_object([]) do |p, list|
      if p["type"] == "row"
        row = p["title"]
      else
        list << [ row, p["title"], p["type"] ]
      end
    end
  end

  it "is the Financial Control dashboard over the last 24 hours, refreshing every 30s" do
    expect(dashboard).to include("uid" => "financial-control", "title" => "Financial Control", "refresh" => "30s")
    expect(dashboard["time"]).to eq("from" => "now-24h", "to" => "now")
  end

  it "has the rows Desempenho, Mais acessadas and Exceções, in this order" do
    expect(panels.select { it["type"] == "row" }.map { it["title"] }).to eq([ "Desempenho", "Mais acessadas", "Exceções" ])
  end

  it "places each panel under its row with its type" do
    expect(panels_by_row).to eq([
      [ "Desempenho", "Latência por ação (p50/p95)", "timeseries" ],
      [ "Desempenho", "Ações mais lentas", "table" ],
      [ "Desempenho", "Duração de jobs (p95)", "timeseries" ],
      [ "Mais acessadas", "Top 10 ações", "bargauge" ],
      [ "Mais acessadas", "Requisições por minuto", "timeseries" ],
      [ "Mais acessadas", "Status HTTP", "bargauge" ],
      [ "Exceções", "Exceções por classe", "timeseries" ],
      [ "Exceções", "Últimas exceções", "logs" ]
    ])
  end

  it "plots p50 and p95 of duration_ms per controller#action" do
    exprs = panel("Latência por ação (p50/p95)")["targets"].map { it["expr"] }

    expect(exprs).to all(include("unwrap payload_duration_ms", "by (route)", 'route="{{.payload_controller}}#{{.payload_action}}"'))
    expect(exprs.map { it[/quantile_over_time\(([\d.]+)/, 1] }).to eq([ "0.5", "0.95" ])
  end

  it "lists the 10 slowest actions by p95 with requests and average db_runtime" do
    table = panel("Ações mais lentas")
    exprs = table["targets"].map { it["expr"] }
    renames = table["transformations"].find { it["id"] == "organize" }.dig("options", "renameByName")

    expect(exprs[0]).to start_with("topk(10, quantile_over_time(0.95,").and include("unwrap payload_duration_ms")
    expect(exprs[1]).to include("count_over_time")
    expect(exprs[2]).to include("avg_over_time").and include("unwrap payload_db_runtime")
    expect(renames).to eq("route" => "Ação", "Value #A" => "p95 (ms)", "Value #B" => "Requisições", "Value #C" => "DB médio (ms)")
    expect(table["transformations"].first).to eq("id" => "joinByField", "options" => { "byField" => "route", "mode" => "inner" })
    expect(table["transformations"]).to include(
      { "id" => "sortBy", "options" => { "sort" => [ { "field" => "p95 (ms)", "desc" => true } ] } },
      { "id" => "limit", "options" => { "limitField" => 10 } }
    )
  end

  it "plots p95 of job duration per job_class" do
    expr = panel("Duração de jobs (p95)")["targets"].sole["expr"]

    expect(expr).to include(%({service="jobs", name="active_job.completed"}), "quantile_over_time(0.95,", "unwrap payload_duration ", "by (payload_job_class)")
  end

  it "ranks the 10 most requested actions, highest first" do
    top = panel("Top 10 ações")

    expect(top["targets"].sole["expr"]).to start_with("sort_desc(topk(10, sum by (route) (count_over_time(")
    expect(top["transformations"]).to eq([ { "id" => "sortBy", "options" => { "sort" => [ { "field" => "Value #A", "desc" => true } ] } } ])
  end

  it "plots the average requests per minute of each interval, so no request falls between points" do
    rpm = panel("Requisições por minuto")

    expect(rpm["targets"].sole["expr"]).to start_with("sum(rate(").and end_with("[$__interval])) * 60")
    expect(rpm.dig("fieldConfig", "defaults", "unit")).to eq("reqpm")
  end

  it "groups requests into 2xx, 3xx, 4xx and 5xx, showing a class with no requests as zero" do
    expr = panel("Status HTTP")["targets"].sole["expr"]

    expect(expr).to include(%(status_class="{{ substr 0 1 .payload_status }}xx"))
    expect(expr.scan(/label_replace\(vector\(0\), "status_class", "(\dxx)"/).flatten).to eq(%w[2xx 3xx 4xx 5xx])
  end

  it "counts error.reported per exception_class and handled" do
    expect(panel("Exceções por classe")["targets"].sole["expr"]).to start_with(
      'sum by (payload_exception_class, payload_handled) (count_over_time({name="error.reported"} | json'
    )
  end

  it "shows the latest exceptions, newest first, with class, message, backtrace, request, job and user" do
    latest = panel("Últimas exceções")
    expr = latest["targets"].sole["expr"]

    expect(latest.dig("options", "sortOrder")).to eq("Descending")
    expect(expr).to include(
      %(exception_class="payload.exception_class"), %(message="payload.message"), %(backtrace="payload.backtrace"),
      %(request_id="context.request_id"), %(job_id="payload.job_id"), %(user_id="context.user_id")
    )
  end

  # Each query was checked against a live Loki; windows ($__range, $__interval, 1m) and query types matter.
  it "uses exactly these queries, with their windows and query types" do
    queries = panels.reject { it["type"] == "row" }.to_h do |p|
      [ p["title"], p["targets"].map { [ it["queryType"], it["expr"] ] } ]
    end

    expect(queries).to eq(
      'Latência por ação (p50/p95)' => [ [ 'range', 'quantile_over_time(0.5, {service="web", name="action_controller.request_completed"} | json | label_format route="{{.payload_controller}}#{{.payload_action}}" | unwrap payload_duration_ms | __error__="" [$__interval]) by (route)' ], [ 'range', 'quantile_over_time(0.95, {service="web", name="action_controller.request_completed"} | json | label_format route="{{.payload_controller}}#{{.payload_action}}" | unwrap payload_duration_ms | __error__="" [$__interval]) by (route)' ] ],
      'Ações mais lentas' => [ [ 'instant', 'topk(10, quantile_over_time(0.95, {service="web", name="action_controller.request_completed"} | json | label_format route="{{.payload_controller}}#{{.payload_action}}" | unwrap payload_duration_ms | __error__="" [$__range]) by (route))' ], [ 'instant', 'sum by (route) (count_over_time({service="web", name="action_controller.request_completed"} | json | label_format route="{{.payload_controller}}#{{.payload_action}}" [$__range]))' ], [ 'instant', 'avg_over_time({service="web", name="action_controller.request_completed"} | json | label_format route="{{.payload_controller}}#{{.payload_action}}" | unwrap payload_db_runtime | __error__="" [$__range]) by (route)' ] ],
      'Duração de jobs (p95)' => [ [ 'range', 'quantile_over_time(0.95, {service="jobs", name="active_job.completed"} | json | unwrap payload_duration | __error__="" [$__interval]) by (payload_job_class)' ] ],
      'Top 10 ações' => [ [ 'instant', 'sort_desc(topk(10, sum by (route) (count_over_time({service="web", name="action_controller.request_completed"} | json | label_format route="{{.payload_controller}}#{{.payload_action}}" [$__range]))))' ] ],
      'Requisições por minuto' => [ [ 'range', 'sum(rate({service="web", name="action_controller.request_completed"} | json | label_format route="{{.payload_controller}}#{{.payload_action}}" [$__interval])) * 60' ] ],
      'Status HTTP' => [ [ 'instant', 'sum by (status_class) (count_over_time({service="web", name="action_controller.request_completed"} | json | label_format status_class="{{ substr 0 1 .payload_status }}xx" [$__range])) or label_replace(vector(0), "status_class", "2xx", "", "") or label_replace(vector(0), "status_class", "3xx", "", "") or label_replace(vector(0), "status_class", "4xx", "", "") or label_replace(vector(0), "status_class", "5xx", "", "")' ] ],
      'Exceções por classe' => [ [ 'range', 'sum by (payload_exception_class, payload_handled) (count_over_time({name="error.reported"} | json [$__interval]))' ] ],
      'Últimas exceções' => [ [ 'range', '{name="error.reported"} | json exception_class="payload.exception_class", message="payload.message", backtrace="payload.backtrace", request_id="context.request_id", user_id="context.user_id", job_id="payload.job_id" | line_format "{{.exception_class}}: {{.message}} | request_id={{.request_id}} job_id={{.job_id}} user_id={{.user_id}}\\n  {{ .backtrace | trimPrefix \\"[\\\\\\"\\" | trimSuffix \\"\\\\\\"]\\" | replace \\"\\\\\\",\\\\\\"\\" \\"\\\\n  \\" }}"' ] ]
    )
  end

  it "draws one bar per row in Top 10 ações and Status HTTP" do
    [ "Top 10 ações", "Status HTTP" ].each do |title|
      expect(panel(title).dig("options", "reduceOptions")).to eq("calcs" => [ "lastNotNull" ], "values" => true, "fields" => "/^Value #A$/")
    end
  end

  it "queries the loki datasource and selects streams only by service and name" do
    expect(targets.map { it["datasource"] }.uniq).to eq([ { "type" => "loki", "uid" => "loki" } ])
    expect(panels.reject { it["type"] == "row" }.map { it["datasource"] }.uniq).to eq([ { "type" => "loki", "uid" => "loki" } ])

    selectors = targets.flat_map { it["expr"].scan(/\{([a-z_]+="[^"]*"(?:, [a-z_]+="[^"]*")*)\}/).flatten }
    expect(selectors).not_to be_empty
    expect(selectors.flat_map { it.scan(/([a-z_]+)=/).flatten }.uniq).to contain_exactly("service", "name")
  end
end
