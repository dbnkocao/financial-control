require "telemetry/event_subscriber"
require "telemetry/error_subscriber"
require "telemetry/request_context"
require "telemetry/engine"

module Telemetry
  SERVICE_FORMAT = /\A[a-z][a-z0-9_]*\z/

  mattr_accessor :event_subscriber, :error_subscriber, :previous_debug_mode

  # Specs turn telemetry on per example, and compose sets TELEMETRY_SERVICE even for `docker compose run`.
  def self.boot(env: ENV, rails_env: Rails.env)
    start(service: env["TELEMETRY_SERVICE"], dir: Rails.root.join("log/telemetry")) unless rails_env.test?
  end

  def self.start(service:, dir:)
    if service.blank?
      nil
    elsif service.match?(SERVICE_FORMAT)
      # Debug-only events (SQL, template renders) flood the file in development; nothing reads them.
      self.previous_debug_mode = Rails.event.debug_mode?
      Rails.event.debug_mode = false
      self.event_subscriber = EventSubscriber.new(service:, path: Pathname(dir).join("#{service}.jsonl"))
      Rails.event.subscribe(event_subscriber)
      self.error_subscriber = ErrorSubscriber.new
      Rails.error.subscribe(error_subscriber)
      event_subscriber
    else
      Rails.logger.warn "Telemetry disabled: invalid TELEMETRY_SERVICE=#{service}"
      nil
    end
  end

  def self.stop
    Rails.event.unsubscribe(event_subscriber) if event_subscriber
    Rails.error.unsubscribe(error_subscriber) if error_subscriber
    Rails.event.debug_mode = previous_debug_mode unless previous_debug_mode.nil?
    self.previous_debug_mode = nil
    self.event_subscriber = nil
    self.error_subscriber = nil
  end
end
