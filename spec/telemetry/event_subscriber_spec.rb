require "rails_helper"

RSpec.describe Telemetry::EventSubscriber do
  let(:dir) { Pathname(Dir.mktmpdir("telemetry")) }
  let(:path) { dir.join("nested", "web.jsonl") }
  let(:subscriber) { described_class.new(service: "web", path:) }
  let(:timestamp) { Time.utc(2026, 10, 21, 14, 3, 7).to_i * 1_000_000_000 + 123_456_789 }
  let(:event) do
    {
      name: "action_controller.request_completed",
      payload: { controller: "TransactionsController", action: "index", status: 200, duration_ms: 12.5 },
      tags: { graphql: true },
      context: { request_id: "abc-123", user_id: 7 },
      timestamp:,
      source_location: { filepath: "app/controllers/transactions_controller.rb", lineno: 3, label: "TransactionsController#index" }
    }
  end

  after { FileUtils.rm_rf(dir) }

  def lines = path.readlines
  def line = JSON.parse(lines.last)

  it "appends one JSON object per event with exactly the seven keys, each ending in a newline" do
    subscriber.emit(event)
    subscriber.emit(event)

    expect(lines.size).to eq(2)
    expect(lines).to all(end_with("}\n"))
    expect(JSON.parse(lines.first).keys).to eq(%w[timestamp service name payload context tags source_location])
  end

  it "writes the timestamp in UTC ISO 8601 with milliseconds and the process service" do
    subscriber.emit(event)

    expect(line["timestamp"]).to eq("2026-10-21T14:03:07.123Z")
    expect(line["service"]).to eq("web")
  end

  it "keeps name, payload, tags and source_location with the keys Rails delivers" do
    subscriber.emit(event)

    expect(line["name"]).to eq("action_controller.request_completed")
    expect(line["payload"]).to eq("controller" => "TransactionsController", "action" => "index", "status" => 200, "duration_ms" => 12.5)
    expect(line["tags"]).to eq("graphql" => true)
    expect(line["source_location"]).to eq(
      "filepath" => "app/controllers/transactions_controller.rb", "lineno" => 3, "label" => "TransactionsController#index"
    )
  end

  it "writes a missing source_location as null" do
    subscriber.emit(event.except(:source_location))

    expect(line).to include("source_location" => nil)
  end

  it "masks context values whose key matches filter_parameters" do
    subscriber.emit(event.merge(context: { request_id: "abc-123", email: "daniel@example.com" }))

    expect(line["context"]).to eq("request_id" => "abc-123", "email" => "[FILTERED]")
  end

  it "creates the directory when it does not exist" do
    expect(path.dirname).not_to exist

    subscriber.emit(event)

    expect(lines.size).to eq(1)
  end

  it "recreates the file when it was deleted" do
    subscriber.emit(event)
    path.delete

    subscriber.emit(event)

    expect(lines.size).to eq(1)
  end

  TelemetryHelpers::WRITE_FAILURES.each do |failure, logged|
    context "when writing the line raises #{failure.class}" do
      before do
        allow(File).to receive(:open).and_call_original
        allow(File).to receive(:open).with(path, "a").and_raise(failure)
        allow(Rails.logger).to receive(:error)
      end

      it "does not raise and logs the failure" do
        expect { subscriber.emit(event) }.not_to raise_error

        expect(Rails.logger).to have_received(:error).with("Telemetry write failed: #{logged}")
      end
    end
  end
end
