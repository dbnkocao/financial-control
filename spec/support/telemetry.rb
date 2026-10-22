module TelemetryHelpers
  # Unrelated failure classes, so a rescue narrowed to one of them fails the spec.
  WRITE_FAILURES = {
    Errno::ENOSPC.new => "Errno::ENOSPC: No space left on device",
    Errno::EACCES.new => "Errno::EACCES: Permission denied",
    IOError.new("closed stream") => "IOError: closed stream"
  }.freeze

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
