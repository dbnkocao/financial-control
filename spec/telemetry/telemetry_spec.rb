require "rails_helper"
require "open3"

RSpec.describe Telemetry do
  let(:dir) { Pathname(Dir.mktmpdir("telemetry")).join("telemetry") }

  before { allow(Rails.logger).to receive(:warn) }

  after do
    described_class.stop
    FileUtils.rm_rf(dir.dirname)
  end

  describe "booting the app" do
    let(:path) { Rails.root.join("log/telemetry/boot_check.jsonl") }

    after { FileUtils.rm_f(path) }

    it "writes events to log/telemetry/<TELEMETRY_SERVICE>.jsonl when development boots with TELEMETRY_SERVICE set" do
      output, status = Open3.capture2e(
        { "RAILS_ENV" => "development", "TELEMETRY_SERVICE" => "boot_check" },
        "bin/rails", "runner", %(Rails.event.notify("boot.checked", ok: true)),
        chdir: Rails.root.to_s
      )

      expect(status).to be_success, output
      expect(path.readlines.map { JSON.parse(it).values_at("service", "name") }).to include([ "boot_check", "boot.checked" ])
    end
  end

  describe ".boot" do
    before { allow(described_class).to receive(:start) }

    it "starts with TELEMETRY_SERVICE and log/telemetry outside the test environment" do
      described_class.boot(env: { "TELEMETRY_SERVICE" => "web" }, rails_env: "development".inquiry)

      expect(described_class).to have_received(:start).with(service: "web", dir: Rails.root.join("log/telemetry"))
    end

    it "does not start in the test environment" do
      described_class.boot(env: { "TELEMETRY_SERVICE" => "web" }, rails_env: "test".inquiry)

      expect(described_class).not_to have_received(:start)
    end
  end

  [ nil, "" ].each do |service|
    it "stays off without writing or warning when TELEMETRY_SERVICE is #{service.inspect}" do
      expect(described_class.start(service:, dir:)).to be_nil

      Rails.event.notify("demo.happened", amount: 1)

      expect(dir).not_to exist
      expect(Rails.logger).not_to have_received(:warn)
    end
  end

  it "stays off and warns once when TELEMETRY_SERVICE has an invalid value" do
    expect(described_class.start(service: "Web-1", dir:)).to be_nil

    Rails.event.notify("demo.happened", amount: 1)

    expect(dir).not_to exist
    expect(Rails.logger).to have_received(:warn).with("Telemetry disabled: invalid TELEMETRY_SERVICE=Web-1").once
  end

  it "writes every Rails event to <dir>/<service>.jsonl when the service is valid" do
    described_class.start(service: "jobs", dir:)

    Rails.event.notify("demo.happened", amount: 1)

    line = JSON.parse(dir.join("jobs.jsonl").readlines.last)
    expect(line).to include("service" => "jobs", "name" => "demo.happened", "payload" => { "amount" => 1 })
  end

  it "masks payload values whose key matches filter_parameters" do
    described_class.start(service: "web", dir:)

    Rails.event.notify("user.signed_up", password: "secret", amount: 1)

    line = JSON.parse(dir.join("web.jsonl").readlines.last)
    expect(line["payload"]).to eq("password" => "[FILTERED]", "amount" => 1)
  end

  context "when Rails.event is in debug mode, as in development" do
    before { Rails.event.debug_mode = true }
    after { Rails.event.debug_mode = false }

    it "skips debug-only events and keeps the others" do
      described_class.start(service: "web", dir:)

      Rails.event.debug("active_record.sql", sql: "SELECT 1")
      Rails.event.notify("demo.happened", amount: 1)

      names = dir.join("web.jsonl").readlines.map { JSON.parse(it)["name"] }
      expect(names).to eq([ "demo.happened" ])
    end

    it "restores debug mode after stop" do
      described_class.start(service: "web", dir:)
      described_class.stop

      expect(Rails.event.debug_mode?).to be(true)
    end
  end

  it "stops writing after stop" do
    described_class.start(service: "web", dir:)
    described_class.stop

    Rails.event.notify("demo.happened", amount: 1)

    expect(dir).not_to exist
  end

  it "does not hand a failed write to Rails.error" do
    reports = []
    collector = Object.new.tap { |c| c.define_singleton_method(:report) { |error, **| reports << error } }
    Rails.error.subscribe(collector)
    allow(File).to receive(:open).and_call_original
    allow(File).to receive(:open).with(dir.join("web.jsonl"), "a").and_raise(Errno::ENOSPC)
    allow(Rails.logger).to receive(:error)
    described_class.start(service: "web", dir:)

    expect { Rails.event.notify("demo.happened", amount: 1) }.not_to raise_error

    expect(reports).to be_empty
    expect(Rails.logger).to have_received(:error).with("Telemetry write failed: Errno::ENOSPC: No space left on device").once
  ensure
    Rails.error.unsubscribe(collector)
  end
end
