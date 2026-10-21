module Telemetry
  class ErrorSubscriber
    BACKTRACE_LIMIT = 20

    def report(error, handled:, severity:, context:, source:)
      Rails.event.notify("error.reported", payload_for(error, handled:, severity:, source:, job: context[:job]))
    end

    private
      def payload_for(error, handled:, severity:, source:, job:)
        {
          exception_class: error.class.name,
          message: error.message,
          backtrace: Rails.backtrace_cleaner.clean(error.backtrace || []).first(BACKTRACE_LIMIT),
          handled:,
          severity: severity.to_s,
          source:,
          **job_fields(job)
        }
      end

      def job_fields(job)
        if job
          { job_class: job.class.name, job_id: job.job_id }
        else
          {}
        end
      end
  end
end
