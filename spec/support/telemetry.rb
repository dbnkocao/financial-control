module TelemetryHelpers
  def telemetry_path = @telemetry_path

  def telemetry_lines(name = nil)
    lines = telemetry_path.exist? ? telemetry_path.readlines.map { JSON.parse(it) } : []
    name ? lines.select { it["name"] == name } : lines
  end
end

RSpec.configure do |config|
  config.include TelemetryHelpers, :telemetry

  config.around(:each, :telemetry) do |example|
    dir = Pathname(Dir.mktmpdir("telemetry"))
    @telemetry_path = dir.join("web.jsonl")
    Telemetry.start(service: "web", dir:)
    example.run
  ensure
    Telemetry.stop
    FileUtils.rm_rf(dir)
  end
end
