module Telemetry
  class Engine < ::Rails::Engine
    initializer "telemetry.request_context" do |app|
      app.middleware.insert_after ActionDispatch::RequestId, Telemetry::RequestContext
    end

    config.after_initialize { Telemetry.boot }
  end
end
