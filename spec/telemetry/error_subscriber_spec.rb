require "rails_helper"

RSpec.describe Telemetry::ErrorSubscriber, :telemetry do
  def reported = telemetry_lines("error.reported")

  def error_with_backtrace(lines)
    ArgumentError.new("boom").tap { it.set_backtrace(lines) }
  end

  it "emits error.reported for a handled report with severity warning" do
    Rails.error.report(error_with_backtrace([ "#{Rails.root}/app/models/import.rb:10:in 'process'" ]), handled: true, source: "application.test")

    expect(reported.size).to eq(1)
    expect(reported.first["payload"]).to eq(
      "exception_class" => "ArgumentError",
      "message" => "boom",
      "backtrace" => [ "app/models/import.rb:10:in 'process'" ],
      "handled" => true,
      "severity" => "warning",
      "source" => "application.test"
    )
  end

  it "reports an unhandled error with severity error" do
    Rails.error.report(error_with_backtrace([]), handled: false)

    expect(reported.first["payload"]).to include("handled" => false, "severity" => "error", "source" => "application")
  end

  it "keeps at most 20 backtrace lines, cleaned by the Rails backtrace cleaner" do
    gem_line = "/usr/local/bundle/gems/rack-3.2.0/lib/rack/builder.rb:5:in 'call'"
    app_lines = (1..30).map { "#{Rails.root}/app/models/import.rb:#{it}:in 'process'" }

    Rails.error.report(error_with_backtrace([ gem_line, *app_lines ]))

    backtrace = reported.first.dig("payload", "backtrace")
    expect(backtrace.size).to eq(20)
    expect(backtrace.first).to eq("app/models/import.rb:1:in 'process'")
    expect(backtrace.last).to eq("app/models/import.rb:20:in 'process'")
  end

  it "writes an empty backtrace for an error that was never raised" do
    Rails.error.report(ArgumentError.new("boom"))

    expect(reported.first.dig("payload", "backtrace")).to eq([])
  end

  it "has no job fields outside a job" do
    Rails.error.report(error_with_backtrace([]))

    expect(reported.first["payload"].keys).not_to include("job_class", "job_id")
  end

  it "writes one line when the same error is reported twice" do
    error = error_with_backtrace([])

    Rails.error.report(error)
    Rails.error.report(error)

    expect(reported.size).to eq(1)
  end
end
