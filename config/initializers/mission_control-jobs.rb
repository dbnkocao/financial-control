# Dashboard is only mounted in development (config/routes.rb) and inherits
# ApplicationController by default, so it's already gated by the app's own
# session authentication (require_authentication). No need to also require
# Mission Control's built-in HTTP Basic Auth on top of that.
MissionControl::Jobs.http_basic_auth_enabled = false if Rails.env.development?
