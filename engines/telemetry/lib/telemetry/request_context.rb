module Telemetry
  class RequestContext
    def initialize(app)
      @app = app
    end

    def call(env)
      Rails.event.set_context(request_id: env["action_dispatch.request_id"])
      @app.call(env)
    end
  end
end
