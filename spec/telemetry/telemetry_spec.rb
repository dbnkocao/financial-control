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
    # Reports the boot result without emitting events, so nothing lands where the compose Alloy reads.
    let(:probe) do
      <<~RUBY
        subscriber = Telemetry.event_subscriber
        print JSON.generate(
          subscribed: Rails.event.subscribers.any? { it[:subscriber].equal?(subscriber) },
          service: subscriber&.instance_variable_get(:@service),
          path: subscriber&.instance_variable_get(:@path).to_s
        )
      RUBY
    end

    it "subscribes for TELEMETRY_SERVICE with log/telemetry when development boots, without writing" do
      before = Rails.root.glob("log/telemetry/*")

      output, status = Open3.capture2e(
        { "RAILS_ENV" => "development", "TELEMETRY_SERVICE" => "boot_check" },
        "bin/rails", "runner", probe,
        chdir: Rails.root.to_s
      )

      expect(status).to be_success, output
      expect(JSON.parse(output.lines.last)).to eq(
        "subscribed" => true, "service" => "boot_check", "path" => Rails.root.join("log/telemetry/boot_check.jsonl").to_s
      )
      expect(Rails.root.glob("log/telemetry/*")).to eq(before)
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

  # One value per rule of ^[a-z][a-z0-9_]*$: uppercase, a character outside [a-z0-9_], a leading digit.
  [ "Web", "web-1", "1web" ].each do |service|
    it "stays off and warns once when TELEMETRY_SERVICE is #{service.inspect}" do
      expect(described_class.start(service:, dir:)).to be_nil

      Rails.event.notify("demo.happened", amount: 1)

      expect(dir).not_to exist
      expect(Rails.logger).to have_received(:warn).with("Telemetry disabled: invalid TELEMETRY_SERVICE=#{service}").once
    end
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

  TelemetryHelpers::WRITE_FAILURES.each do |failure, logged|
    it "does not hand a failed write to Rails.error when it raises #{failure.class}" do
      reports = []
      collector = Object.new.tap { |c| c.define_singleton_method(:report) { |error, **| reports << error } }
      Rails.error.subscribe(collector)
      allow(File).to receive(:open).and_call_original
      allow(File).to receive(:open).with(dir.join("web.jsonl"), "a").and_raise(failure)
      allow(Rails.logger).to receive(:error)
      described_class.start(service: "web", dir:)

      expect { Rails.event.notify("demo.happened", amount: 1) }.not_to raise_error

      expect(reports).to be_empty
      expect(Rails.logger).to have_received(:error).with("Telemetry write failed: #{logged}").once
    ensure
      Rails.error.unsubscribe(collector)
    end
  end
end
