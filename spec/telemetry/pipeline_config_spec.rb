require "rails_helper"

RSpec.describe "Telemetry pipeline config" do
  let(:compose) { YAML.load_file(Rails.root.join("compose.yaml")) }
  let(:services) { compose.fetch("services") }
  let(:alloy) { Rails.root.join("config/telemetry/config.alloy").read }
  let(:datasources) { YAML.load_file(Rails.root.join("config/telemetry/grafana/provisioning/datasources/loki.yaml")).fetch("datasources") }
  let(:loki) { YAML.load_file(Rails.root.join("config/telemetry/loki.yaml"), permitted_classes: [ Date ]) }

  it "runs loki, alloy and grafana with exact image tags" do
    expect(services.slice("loki", "alloy", "grafana").transform_values { it["image"] }).to eq(
      "loki" => "grafana/loki:3.7.9", "alloy" => "grafana/alloy:v1.20.1", "grafana" => "grafana/grafana:13.2.4"
    )
  end

  it "declares TELEMETRY_SERVICE web and jobs on the app services" do
    expect(services.dig("web", "environment", "TELEMETRY_SERVICE")).to eq("web")
    expect(services.dig("jobs", "environment", "TELEMETRY_SERVICE")).to eq("jobs")
  end

  it "publishes only Grafana among the telemetry services, on host port 3001 by default" do
    expect(services.slice("loki", "alloy", "grafana").transform_values { it["ports"] }).to eq(
      "loki" => nil, "alloy" => nil, "grafana" => [ "${GRAFANA_PORT:-3001}:3000" ]
    )
  end

  it "keeps the Alloy read positions in a named volume and reads the app log directory read-only" do
    expect(services.dig("alloy", "command")).to include("--storage.path=/var/lib/alloy/data")
    expect(services.dig("alloy", "volumes")).to contain_exactly(
      "./config/telemetry/config.alloy:/etc/alloy/config.alloy:ro", "./log:/var/log/app:ro", "alloy_data:/var/lib/alloy/data"
    )
    expect(services.dig("alloy", "command")).to eq("run /etc/alloy/config.alloy --storage.path=/var/lib/alloy/data")
    expect(compose.fetch("volumes")).to include("alloy_data", "loki_data")
  end

  it "provisions the default Loki datasource with uid loki" do
    expect(datasources).to contain_exactly(
      include("name" => "Loki", "uid" => "loki", "type" => "loki", "url" => "http://loki:3100", "isDefault" => true)
    )
  end

  it "mounts the Grafana provisioning and dashboards directories read-only" do
    expect(services.dig("grafana", "volumes")).to contain_exactly(
      "./config/telemetry/grafana/provisioning:/etc/grafana/provisioning:ro",
      "./config/telemetry/grafana/dashboards:/var/lib/grafana/dashboards:ro"
    )
  end

  it "loads dashboards from the mounted dashboards directory" do
    providers = YAML.load_file(Rails.root.join("config/telemetry/grafana/provisioning/dashboards/dashboards.yaml")).fetch("providers")

    expect(providers).to contain_exactly(include("type" => "file", "options" => { "path" => "/var/lib/grafana/dashboards" }))
  end

  it "opens Grafana to anonymous viewers and keeps admin/admin for editing" do
    expect(services.dig("grafana", "environment")).to include(
      "GF_AUTH_ANONYMOUS_ENABLED" => "true", "GF_AUTH_ANONYMOUS_ORG_ROLE" => "Viewer",
      "GF_SECURITY_ADMIN_USER" => "admin", "GF_SECURITY_ADMIN_PASSWORD" => "admin"
    )
  end

  it "labels lines only with service, taken from the file name, and name, falling back to unparsed" do
    expect(alloy).to include(%(target_label  = "service"), %(regex         = ".*/([^/]+)\\\\.jsonl"))
    expect(alloy.scan(/stage\.labels \{\s*values = \{([^}]*)\}/m).flatten.map(&:strip)).to eq([ %(name = "") ])
    expect(alloy).to include(%({{ if .Value }}{{ .Value }}{{ else }}unparsed{{ end }}))
    expect(alloy).to match(/stage\.label_drop \{\s*values = \["filename"\]/m)
  end

  it "tails the telemetry files of the mounted app log directory and pushes them to the loki service" do
    expect(alloy).to include(%(path_targets = [{"__path__" = "/var/log/app/telemetry/*.jsonl"}]))
    expect(alloy).to include(%(url = "http://loki:3100/loki/api/v1/push"))
  end

  it "runs Loki with the repository config" do
    expect(services.dig("loki", "command")).to eq("-config.file=/etc/loki/loki.yaml")
    expect(services.dig("loki", "volumes")).to contain_exactly("./config/telemetry/loki.yaml:/etc/loki/loki.yaml:ro", "loki_data:/loki")
  end

  it "takes each line's timestamp from the event, not from the time Alloy read it" do
    expect(alloy).to include(%(expressions = {name = "", timestamp = ""}))
    expect(alloy).to match(/stage\.timestamp \{\s*source = "timestamp"\s*format = "RFC3339Nano"\s*\}/m)
  end

  # Top-level Alloy blocks as { "kind \"label\"" => body }.
  def alloy_blocks = alloy.scan(/^([a-z_.]+ "\w+") \{\n(.*?)^\}/m).to_h

  it "wires file discovery → relabel → file source → process → write" do
    blocks = alloy_blocks

    expect(blocks.keys).to eq([
      %(local.file_match "telemetry"), %(discovery.relabel "telemetry"), %(loki.source.file "telemetry"),
      %(loki.process "telemetry"), %(loki.write "local")
    ])
    expect(blocks[%(discovery.relabel "telemetry")]).to match(/^  targets = local\.file_match\.telemetry\.targets$/)
    expect(blocks[%(loki.source.file "telemetry")]).to match(/^  targets\s+= discovery\.relabel\.telemetry\.output$/)
    expect(blocks[%(loki.source.file "telemetry")]).to match(/^  forward_to = \[loki\.process\.telemetry\.receiver\]$/)
    expect(blocks[%(loki.process "telemetry")]).to match(/^  forward_to = \[loki\.write\.local\.receiver\]$/)
  end

  it "runs the process stages in the order that names unparsed lines before labelling them" do
    stages = alloy_blocks[%(loki.process "telemetry")].scan(/^  stage\.(\w+) \{/).flatten

    expect(stages).to eq(%w[json template labels timestamp label_drop])
  end

  it "turns off the automatic service_name label in Loki" do
    expect(loki.dig("limits_config", "discover_service_name")).to eq([])
  end
end
