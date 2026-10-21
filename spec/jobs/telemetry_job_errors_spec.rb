require "rails_helper"

RSpec.describe "Telemetry for failing jobs", :telemetry, type: :job do
  before do
    stub_const("TelemetryFailingJob", Class.new(ApplicationJob) do
      def perform = raise(ArgumentError, "boom")
    end)
  end

  # Runs the job the way a Solid Queue worker does: in its own thread, inside the app executor.
  def run_as_worker(job)
    Thread.new do
      Rails.application.executor.wrap(source: "application.solid_queue") { ActiveJob::Base.execute(job.serialize) }
    rescue => error
      error
    end.value
  end

  it "writes exactly one unhandled error.reported with the job class and id" do
    job = TelemetryFailingJob.new

    expect(run_as_worker(job)).to be_a(ArgumentError)

    reported = telemetry_lines("error.reported")
    expect(reported.size).to eq(1)
    expect(reported.first["payload"]).to include(
      "exception_class" => "ArgumentError", "message" => "boom", "handled" => false,
      "job_class" => "TelemetryFailingJob", "job_id" => job.job_id
    )
  end
end
