module Telemetry
  class EventSubscriber
    def initialize(service:, path:)
      @service = service
      @path = Pathname(path)
      @mutex = Mutex.new
    end

    # Rails reports a failing subscriber to Rails.error, which telemetry turns into another event,
    # so a write failure must stop here instead of looping.
    def emit(event)
      append(ActiveSupport::JSON.encode(line_for(event)))
    rescue StandardError => error
      Rails.logger.error "Telemetry write failed: #{error.class}: #{error.message}"
    end

    private
      def line_for(event)
        {
          timestamp: Time.at(0, event[:timestamp], :nanosecond).utc.iso8601(3),
          service: @service,
          name: event[:name],
          payload: event[:payload],
          context: context_filter.filter(event[:context]),
          tags: event[:tags],
          source_location: event[:source_location]
        }
      end

      def append(json)
        @mutex.synchronize do
          @path.dirname.mkpath
          File.open(@path, "a") { |file| file.write("#{json}\n") }
        end
      end

      def context_filter
        @context_filter ||= ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)
      end
  end
end
