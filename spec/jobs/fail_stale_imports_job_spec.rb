require "rails_helper"

RSpec.describe FailStaleImportsJob, type: :job do
  it "delegates to Imports::FailStale" do
    service = instance_double(Imports::FailStale, call: nil)
    allow(Imports::FailStale).to receive(:new).and_return(service)

    described_class.perform_now

    expect(service).to have_received(:call)
  end
end
