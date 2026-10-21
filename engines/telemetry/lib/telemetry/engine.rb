module Telemetry
  class Engine < ::Rails::Engine
    initializer "telemetry.request_context" do |app|
      app.middleware.insert_after ActionDispatch::RequestId, Telemetry::RequestContext
    end

    # Specs turn telemetry on per example, and compose sets TELEMETRY_SERVICE even for `docker compose run`.
    config.after_initialize do
      Telemetry.start(service: ENV["TELEMETRY_SERVICE"], dir: Rails.root.join("log/telemetry")) unless Rails.env.test?
    end
  end
end
