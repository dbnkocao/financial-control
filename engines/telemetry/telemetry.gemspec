Gem::Specification.new do |spec|
  spec.name = "telemetry"
  spec.version = "0.1.0"
  spec.authors = [ "Daniel Nascimento" ]
  spec.summary = "Writes Rails structured events and error reports as JSON lines"
  spec.license = "MIT"
  spec.files = Dir["lib/**/*.rb"]
  spec.required_ruby_version = ">= 3.4"

  spec.add_dependency "rails", ">= 8.1"
end
