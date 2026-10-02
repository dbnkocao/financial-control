# Dashboard is only mounted in development (config/routes.rb). Gate it with the
# app's own session authentication by making the engine's controllers inherit
# ApplicationController explicitly (Authentication concern -> require_authentication),
# instead of relying on the gem's default base class. That makes Mission Control's
# built-in HTTP Basic Auth redundant.
if Rails.env.development?
  MissionControl::Jobs.base_controller_class = "ApplicationController"
  MissionControl::Jobs.http_basic_auth_enabled = false
end
