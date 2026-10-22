require "rails_helper"

# Every telemetry config file is pinned to a reviewed copy in spec/fixtures/files/telemetry.
# The copies were checked against the live stack; a change to a config must update its copy on purpose.
RSpec.describe "Pinned telemetry config" do
  def fixture(name) = file_fixture("telemetry/#{name}")
  def yaml(path) = YAML.safe_load_file(path, permitted_classes: [ Date ])
  def config(path) = Rails.root.join("config/telemetry", path)

  it "keeps config.alloy exactly as reviewed" do
    expect(config("config.alloy").read).to eq(fixture("config.alloy").read)
  end

  it "keeps the Loki config exactly as reviewed" do
    expect(yaml(config("loki.yaml"))).to eq(yaml(fixture("loki.yaml")))
  end

  it "keeps the Grafana provisioning exactly as reviewed" do
    expect(yaml(config("grafana/provisioning/datasources/loki.yaml"))).to eq(yaml(fixture("grafana-datasources.yaml")))
    expect(yaml(config("grafana/provisioning/dashboards/dashboards.yaml"))).to eq(yaml(fixture("grafana-dashboards.yaml")))
  end

  it "keeps the Financial Control dashboard exactly as reviewed" do
    expect(JSON.parse(config("grafana/dashboards/financial-control.json").read)).to eq(JSON.parse(fixture("financial-control.json").read))
  end

  it "keeps the telemetry part of compose.yaml exactly as reviewed" do
    compose = yaml(Rails.root.join("compose.yaml"))
    expected = yaml(fixture("compose.yaml"))

    expect(compose["services"].slice("loki", "alloy", "grafana")).to eq(expected["services"])
    expect(%w[web jobs].to_h { [ it, compose.dig("services", it, "environment", "TELEMETRY_SERVICE") ] }).to eq(expected["telemetry_service"])
    expect(compose["volumes"].keys).to include(*expected["volumes"])
  end
end
