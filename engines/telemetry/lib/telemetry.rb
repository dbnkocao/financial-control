require "telemetry/event_subscriber"
require "telemetry/engine"

module Telemetry
  SERVICE_FORMAT = /\A[a-z][a-z0-9_]*\z/

  mattr_accessor :event_subscriber

  def self.start(service:, dir:)
    if service.blank?
      nil
    elsif service.match?(SERVICE_FORMAT)
      self.event_subscriber = EventSubscriber.new(service:, path: Pathname(dir).join("#{service}.jsonl"))
      Rails.event.subscribe(event_subscriber)
      event_subscriber
    else
      Rails.logger.warn "Telemetry disabled: invalid TELEMETRY_SERVICE=#{service}"
      nil
    end
  end

  def self.stop
    Rails.event.unsubscribe(event_subscriber) if event_subscriber
    self.event_subscriber = nil
  end
end
